extends Node

const Catalog = preload("res://game/catalog.gd")
const Simulation = preload("res://game/simulation.gd")
const RATE := 22050
const VOICES := 20
const CHAIN_SECONDS := 1.15
const MUSIC_DB := -13.5
const MENU_MUSIC_DB := -12.0
const DECOY_CRY = preload("res://audio/gros-bebe.wav")
const BOSS_PITCH := {"boss": 0.67, "raclure": 0.71, "wendigo": 0.82, "symbiote": 0.55, "elite": 1.15}
const SHOTS := [
	# Duration, body frequency, muzzle brightness, action delay.
	[0.31, 110.0, 7150.0, 0.045], # M4A1
	[0.40, 80.0, 4900.0, 0.065],  # AK-47
	[0.68, 61.0, 3400.0, 0.295],  # SPAS-12
	[0.23, 148.0, 8000.0, 0.039], # MP5
	[0.88, 52.0, 6100.0, 0.445],  # M82
	[0.36, 98.0, 5700.0, 0.050]   # M249
]

var _sounds := {}
var _lock := AudioStreamPlayer.new()
var _air := AudioStreamPlayer.new()
var _music := AudioStreamPlayer.new()
var _menu_music := AudioStreamPlayer.new()
var _menu_click := AudioStreamPlayer.new()
var _kill := AudioStreamPlayer.new()
var _chain := AudioStreamPlayer.new()
var _wendigo_cry := AudioStreamPlayer.new()
var _pool: Array[AudioStreamPlayer2D] = []
var _limiter := AudioEffectHardLimiter.new()
var _decoy_sample: AudioStream = DECOY_CRY
var _decoys := {}
var _cursor := 0
var _rng := RandomNumberGenerator.new()
var _buffer := PackedFloat32Array()
var _players := {}
var _here := Vector2.ZERO
var _me := 1
var _phase := ""
var _hp := 0
var _reload := 0.0
var _windup := false
var _growl := 0.0
var _impact := 0.0
var _streak := 0
var _streak_left := 0.0
var _accent_left := 0.0
var _duck := 0.0
var _background_wanted := false
var _in_match := false
var _paused := false
var _wendigo_active := false
var _last_white_lady := 0
var _weapon_stage := -1
var _weapon_annex_count := 0

@export_range(-40.0, 0.0, 0.5, "suffix:dB") var wendigo_cry_db := -8.0
@export_range(-40.0, 0.0, 0.5, "suffix:dB") var white_lady_cry_db := -13.0

func _ready() -> void:
	# The mix also includes chest reveals, which send directly to Master.
	_limiter.ceiling_db = -1.5
	AudioServer.add_bus_effect(0, _limiter)
	for player in [_lock, _air, _music, _menu_music, _menu_click, _kill, _chain, _wendigo_cry]:
		add_child(player)
	_lock.stream = preload("res://audio/lock.wav")
	_lock.volume_db = -9.0
	var score := preload("res://audio/dock-score.ogg").duplicate() as AudioStreamOggVorbis
	score.loop = true
	_music.stream = score
	_music.volume_db = MUSIC_DB
	var menu_score := preload("res://audio/menu-score.ogg").duplicate() as AudioStreamOggVorbis
	menu_score.loop = true
	_menu_music.stream = menu_score
	_menu_music.volume_db = MENU_MUSIC_DB
	_wendigo_cry.stream = preload("res://audio/wendigo-screech.wav")
	_build_sounds()
	_sounds.breath = preload("res://audio/zombie-breath.wav")
	_sounds.snarl = preload("res://audio/zombie-snarl.wav")
	_sounds.bark = preload("res://audio/hound-bark.wav")
	_sounds.howl = preload("res://audio/hound-howl.wav")
	_sounds.white_lady_cry = preload("res://audio/white-lady-screech.wav")
	_air.stream = _sounds.air
	_menu_click.stream = _sounds.click
	_menu_click.volume_db = -19.0
	_kill.stream = _sounds.kill
	for i in VOICES:
		var voice := AudioStreamPlayer2D.new()
		voice.panning_strength = 0.85
		add_child(voice)
		_pool.append(voice)

func _exit_tree() -> void:
	for player in [_lock, _air, _music, _menu_music, _menu_click, _kill, _chain, _wendigo_cry]:
		player.stop()
	for voice in _pool:
		voice.stop()
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _limiter:
			AudioServer.remove_bus_effect(0, i)
			break

func set_muted(muted: bool) -> void:
	AudioServer.set_bus_mute(0, muted)
	if muted:
		_stop_one_shots()
		_clear_decoys()
		_streak = 0
		_streak_left = 0.0
		_accent_left = 0.0
	_update_background()

func intro() -> void:
	_background_wanted = false
	_air.stop()
	_music.stop()
	_menu_music.stop()
	if not AudioServer.is_bus_mute(0):
		_lock.play()

func menu() -> void:
	_reset(false)

func start() -> void:
	_reset(true)

func click() -> void:
	if not AudioServer.is_bus_mute(0):
		_menu_click.play()

func _reset(match_playing: bool) -> void:
	_background_wanted = true
	_in_match = match_playing
	_players = {}
	_phase = ""
	_hp = 0
	_reload = 0.0
	_windup = false
	_growl = 0.0
	_impact = 0.0
	_streak = 0
	_streak_left = 0.0
	_accent_left = 0.0
	_duck = 0.0
	_wendigo_active = false
	_last_white_lady = 0
	_weapon_stage = -1
	_weapon_annex_count = 0
	_set_paused(false)
	_stop_one_shots()
	_clear_decoys()
	_air.stop()
	_air.volume_db = -36.0
	_music.stop()
	_menu_music.stop()
	_music.volume_db = MUSIC_DB
	_update_background()

func _stop_one_shots() -> void:
	for player in [_lock, _kill, _chain, _menu_click, _wendigo_cry]:
		player.stop()
	for voice in _pool:
		voice.stop()

func _set_paused(value: bool) -> void:
	_paused = value
	for voice in _pool:
		voice.stream_paused = value
	for player in [_kill, _chain, _wendigo_cry]:
		player.stream_paused = value
	for voice in _decoys.values():
		voice.stream_paused = value

func _update_background() -> void:
	var halted := _paused or AudioServer.is_bus_mute(0)
	_air.stream_paused = halted
	_music.stream_paused = halted
	_menu_music.stream_paused = halted
	if halted or not _background_wanted:
		return
	if _in_match:
		if not _air.playing:
			_air.play()
		if not _music.playing:
			_music.play()
	elif not _menu_music.playing:
		_menu_music.play()

func _position(voice: AudioStreamPlayer2D, offset: Vector2, distance: float) -> void:
	var size := get_viewport().get_visible_rect().size
	var scale := size.x / 44.0
	voice.max_distance = maxf(1.0, distance * scale)
	voice.position = size * 0.5 + offset * scale

func _play(key: String, db: float, offset := Vector2.ZERO, pitch := 1.0, distance := 37.0) -> void:
	if _paused or AudioServer.is_bus_mute(0):
		return
	var voice := _pool[_cursor]
	_cursor = (_cursor + 1) % VOICES
	_position(voice, offset, distance)
	voice.volume_db = db
	voice.pitch_scale = pitch * _rng.randf_range(0.96, 1.04)
	voice.stream = _sounds[key]
	voice.play()

func render(state: Dictionary, local_id: int, dt: float) -> void:
	if not state.players.has(local_id):
		return
	_players = state.players
	_me = local_id
	var player: Dictionary = _players[local_id]
	_here = player.pos
	if _paused != (dt <= 0.0):
		_set_paused(dt <= 0.0)
		_update_background()
	if _paused:
		return
	_impact -= dt
	_streak_left -= dt
	_accent_left -= dt
	_duck = move_toward(_duck, 0.0, dt * 13.0)
	var score_db := MUSIC_DB - _duck - (8.0 if state.phase == "over" else 0.0)
	_music.volume_db = move_toward(_music.volume_db, score_db, dt * 36.0)
	if _phase != state.phase:
		_phase = state.phase
		if _phase == "fight":
			if state.dogs:
				_play("howl", -9.0, Vector2.ZERO, 0.89)
			if state.boss:
				_boss_arrival(state.get("boss_kind", "boss"))
			elif not state.dogs:
				_play("alert", -16.0)
			_growl = 1.55
		elif _phase == "over":
			_play("over", -13.0)
			_clear_decoys()
		elif _phase == "break" and state.wave > 1:
			_play("latch", -15.0)
	if _phase == "over":
		return
	var wendigo_active: bool = state.get("wendigo_active", false)
	if wendigo_active and not _wendigo_active and not AudioServer.is_bus_mute(0):
		_wendigo_cry.volume_db = wendigo_cry_db
		_wendigo_cry.play()
		_growl = maxf(_growl, _wendigo_cry.stream.get_length())
	_wendigo_active = wendigo_active
	_white_lady_arrivals(state.enemies)
	_sync_decoys(state.get("throwables", {}))
	if player.hp < _hp:
		_play("hurt", -10.0)
	_hp = player.hp
	var stage: int = player.weapon_stage
	var annexes: Dictionary = player.get("weapon_annexes", {})
	var weapon_changed: bool = _weapon_stage >= 0 and stage > _weapon_stage and annexes.size() > _weapon_annex_count and player.life == "alive"
	if weapon_changed:
		_play("latch", -15.0, Vector2.ZERO, 1.12)
	_weapon_stage = stage
	_weapon_annex_count = annexes.size()
	if player.reload > 0 and _reload <= 0:
		_play("eject", -15.0)
	if not weapon_changed and _reload > 0.26 and player.reload <= 0.26 and player.hp > 0:
		_play("latch", -14.0)
	_reload = player.reload
	if _phase != "fight" or state.freeze > 0:
		_windup = false
		return
	_enemies(state.enemies, dt)

func _white_lady_arrivals(enemies: Dictionary) -> void:
	var newest := _last_white_lady
	for eid: int in enemies:
		var enemy: Dictionary = enemies[eid]
		if eid <= _last_white_lady or enemy.kind != "white_lady":
			continue
		# Enemy IDs increase throughout a match, so missed event packets cannot replay the cue.
		newest = maxi(newest, eid)
		_play("white_lady_cry", white_lady_cry_db, enemy.pos - _here, 1.0, 42.0)
	_last_white_lady = newest

func _boss_arrival(kind: String) -> void:
	match kind:
		"wendigo": pass # Its arrival cue follows the Wendigo activation in the snapshot.
		"symbiote": _play("absorb", -10.0, Vector2.ZERO, 0.67)
		"boss": _play("snarl", -10.0, Vector2.ZERO, 0.65)
		_: _play("warning", -13.0, Vector2.ZERO, 1.15)

func _enemies(enemies: Dictionary, dt: float) -> void:
	_growl -= dt
	var winding_up := false
	var nearest := 18.0
	var foe: Dictionary = {}
	for enemy: Dictionary in enemies.values():
		if enemy.windup > 0 and not winding_up:
			winding_up = true
			if not _windup:
				_play("warning", -10.0, enemy.pos - _here, BOSS_PITCH.get(enemy.kind, 1.0))
		if _growl <= 0 and enemy.kind != "elite":
			var distance := _here.distance_to(enemy.pos)
			if distance < nearest:
				nearest = distance
				foe = enemy
	_windup = winding_up
	if foe.is_empty():
		return
	var offset: Vector2 = foe.pos - _here
	var pitch: float = BOSS_PITCH.get(foe.kind, _rng.randf_range(0.88, 1.13))
	var growl := "breath" if _rng.randf() < 0.48 else "snarl"
	match foe.kind:
		"dog": _play("bark", -10.5, offset, pitch, 25.0)
		"wendigo": _play("howl", -13.0, offset, pitch, 31.0)
		"symbiote": _play("absorb", -13.0, offset, pitch, 31.0)
		_: _play(growl, -13.0, offset, pitch, 20.0 if foe.kind in ["zombie", "runner"] else 29.0)
	_growl = _rng.randf_range(1.7, 3.2)

func _clear_decoys() -> void:
	for voice in _decoys.values():
		voice.stop()
		voice.queue_free()
	_decoys.clear()

func _sync_decoys(items: Dictionary) -> void:
	if _decoy_sample == null or AudioServer.is_bus_mute(0):
		return
	for uid in _decoys.keys():
		if not items.has(uid) or items[uid].ttl <= 0.0:
			_decoys[uid].stop()
			_decoys[uid].queue_free()
			_decoys.erase(uid)
	for uid in items:
		var item: Dictionary = items[uid]
		if item.kind != "decoy" or not item.armed or item.ttl <= 0.0:
			continue
		var offset: Vector2 = item.pos - _here
		if _decoys.has(uid):
			_position(_decoys[uid], offset, Simulation.DECOY_RANGE)
			continue
		# Snapshot age also aligns audio if an unreliable event was missed.
		var elapsed := Simulation.DECOY_DURATION - float(item.ttl)
		if elapsed >= _decoy_sample.get_length():
			continue
		var cry := AudioStreamPlayer2D.new()
		cry.stream = _decoy_sample
		cry.panning_strength = 0.92
		cry.volume_db = -12.0
		add_child(cry)
		_position(cry, offset, Simulation.DECOY_RANGE)
		_decoys[uid] = cry
		cry.play(maxf(0.0, elapsed))

func _confirm_kills(count: int) -> void:
	var previous := _streak if _streak_left > 0.0 else 0
	_streak = mini(previous + count, 10)
	_streak_left = CHAIN_SECONDS
	_kill.volume_db = -18.0 + minf(8.0, (_streak - 1) * 1.15)
	_kill.pitch_scale = 1.0 + minf(0.43, (_streak - 1) * 0.054)
	_kill.play()
	if _streak < 3 or (_accent_left > 0.0 and (previous >= 6 or (_streak < 6 and previous >= 3))):
		return
	var surge := _streak >= 6
	_chain.stream = _sounds.surge if surge else _sounds.chain
	_chain.volume_db = -12.0 if surge else -17.0
	_chain.pitch_scale = 1.0 + (_streak - 3) * 0.03
	_chain.play()
	_accent_left = 0.28
	_duck = maxf(_duck, 5.0 if surge else 2.0)

func _shot(event: Dictionary, own: bool) -> void:
	var player: Dictionary = _players.get(event.id, {})
	var cls: int = player.get("cls", 0)
	var stage: int = event.get("weapon_stage", player.get("weapon_stage", Catalog.FINAL_WEAPON_STAGE))
	var offset: Vector2 = event.pos - _here
	var heavy := cls in [2, 4]
	var remote_trim := 0.0 if own else 7.0
	if stage == 0:
		var pistol_pitch: float = [1.0, 1.04, 0.95, 1.16, 0.83, 1.12][cls]
		_play("heavy_pistol" if heavy else "pistol", -12.0 - remote_trim, offset, pistol_pitch, 27.0)
		return
	var profile := cls
	var pitch := 1.0
	if stage == 1:
		# Compact SMGs use a short report. The SKS uses a rifle report.
		profile = [3, 1, 2, 3, 1, 3][cls]
		pitch = [0.97, 1.17, 1.24, 1.16, 0.92, 0.88][cls]
	elif stage == 2:
		pitch = [1.14, 1.08, 1.13, 1.05, 1.19, 1.12][cls]
	var level := -9.0 if heavy else -11.0
	_play("shot%d" % profile, level - remote_trim, offset, pitch)

func fx(events: Array) -> void:
	if _paused or AudioServer.is_bus_mute(0):
		return
	var kills := 0
	var impact := {}
	var impact_score := -INF
	for event: Dictionary in events:
		var own: bool = event.get("id", 0) == _me
		match event.type:
			"elite_shot":
				_play("shot1", -15.0, event.pos - _here, 0.84)
			"roll":
				_play("eject", -14.0, event.pos - _here, 0.66)
			"loot":
				var recipients: Array = event.get("recipients", [event.id])
				if not recipients.has(_me):
					_play("latch", -19.0, event.pos - _here)
			"shot":
				_shot(event, own)
			"kill":
				if event.kind in Simulation.LARGE_ENEMIES:
					_play("snarl", -11.0, event.pos - _here, BOSS_PITCH[event.kind] * 0.79)
				if own:
					kills += 1
			"hit":
				if _impact <= 0.0 and not event.get("bleeding", false) and event.damage > 0:
					var score := (28.0 if own else 0.0) + minf(event.damage, 150.0) * .10 - _here.distance_to(event.pos)
					if score > impact_score:
						impact = event
						impact_score = score
			"raclure_grab":
				var grabbed: bool = event.target == _me
				_play("grab", -13.0 if grabbed else -20.0, Vector2.ZERO if grabbed else event.pos - _here)
			"raclure_arm_break":
				_play("arm_break", -12.0, event.pos - _here, 1.0, 27.0)
			"throw":
				_play("throw", -14.0 if own else -21.0, event.pos - _here, 1.12 if event.kind == "decoy" else 0.95)
			"decoy_start":
				_play("latch", -16.0, event.pos - _here, 1.40, Simulation.DECOY_RANGE)
			"explosion":
				_play("explosion", -8.0, event.pos - _here, 1.0, 42.0)
				if _here.distance_squared_to(event.pos) < 225.0:
					_duck = maxf(_duck, 6.5)
			"absorb":
				_play("absorb", -13.0, event.pos - _here, 1.1)
			"smash":
				_play("smash", -8.0, event.pos - _here, BOSS_PITCH.get(event.get("kind", "boss"), 1.0))
			"door":
				_play("gate", -13.0, _players.get(event.id, {}).get("pos", _here) - _here)
			"pickup":
				var kind: String = event.get("kind", "")
				if own or kind == "freeze":
					var pitch: float = {"freeze": 0.76, "heal": 0.92, "shield": 1.04, "cash": 1.18, "fury": 1.28}.get(kind, 1.0)
					_play("pickup", -16.0, Vector2.ZERO, pitch)
			"revive":
				_play("pickup", -16.0 if own else -21.0, event.pos - _here, 0.82)
			"upgrade":
				if own:
					_play("latch", -13.0, Vector2.ZERO, 1.35)
			"economy_payment":
				if own:
					_play("click", -16.0, Vector2.ZERO, 0.88)
			"economy_activate":
				_play("pickup", -17.0, Vector2.ZERO, 0.72)
			"down":
				_play("alert", -14.0 if own else -19.0, Vector2.ZERO if own else event.pos - _here, 0.55)
			"train_charged":
				_play("latch", -13.0, Vector2.ZERO, 1.08)
			"train_gate_open":
				_play("gate", -13.0, Vector2.ZERO, .93)
			"train_departure":
				_play("departure", -12.0)
	if not impact.is_empty():
		var direct: bool = impact.id == _me
		var weight := minf(1.0, float(impact.damage) / 140.0)
		_play("hit", (-20.0 if direct else -25.0) + 2.0 * weight, impact.pos - _here, 1.08 - .24 * weight, 30.0)
		_impact = .075
	if kills > 0:
		_confirm_kills(kills)

# Synthesiser. Mix filtered noise, decaying transients and pitch sweeps into
# one mono buffer, with occasional short reflections for the concrete yard.
func _begin(seconds: float) -> void:
	_buffer = PackedFloat32Array()
	_buffer.resize(ceili(seconds * RATE))

func _noise(start: float, seconds: float, level: float, low: float, high: float, decay := 5.0, attack := 0.001) -> void:
	var first := int(start * RATE)
	var count := int(seconds * RATE)
	var upper := 1.0 - exp(-TAU * high / RATE)
	var lower := 1.0 - exp(-TAU * low / RATE)
	var a := 0.0
	var b := 0.0
	var gain := level / sqrt(upper)
	var fade := 1.0 / maxf(1, attack * RATE)
	for i in mini(count, _buffer.size() - first):
		var x := float(i) / count
		a += upper * (_rng.randf_range(-1, 1) - a)
		b += lower * (a - b)
		_buffer[first + i] += (a - b) * gain * minf(i * fade, 1) * exp(-decay * x) * (1.0 - x * x)

func _sweep(start: float, seconds: float, level: float, hz: float, bend: float, decay := 5.0, rough := 0.0, attack := 0.001) -> void:
	var first := int(start * RATE)
	var count := int(seconds * RATE)
	var phase := 0.0
	var fade := 1.0 / maxf(1, attack * RATE)
	for i in mini(count, _buffer.size() - first):
		var x := float(i) / count
		var freq := hz + bend * exp(-10.0 * x)
		phase += TAU * freq / RATE + rough * _rng.randf_range(-1, 1)
		_buffer[first + i] += sin(phase) * level * minf(i * fade, 1) * exp(-decay * x) * (1 - x * x)

func _metal(at: float, power := 1.0) -> void:
	_noise(at, 0.039, power, 1100, 8900)
	_sweep(at, 0.059, 0.27 * power, 1810, 930)
	_sweep(at, 0.077, 0.27 * power, 862, 120)
	_noise(at + 0.023, 0.055, 0.65 * power, 400, 4600)

func _store(key: String, reflections := false, loop := false) -> void:
	if reflections:
		for seconds in [0.037, 0.089, 0.146]:
			var delay := int(seconds * RATE)
			var mix: float = 0.22 - seconds
			for i in range(delay, _buffer.size()):
				_buffer[i] += _buffer[i - delay] * mix
	var bytes := PackedByteArray()
	bytes.resize(_buffer.size() * 2)
	for i in _buffer.size():
		var sample := tanh(_buffer[i]) * minf(1.0, (_buffer.size() - i) / 160.0)
		bytes.encode_s16(i * 2, int(sample * 31000))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	sound.data = bytes
	if loop:
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_end = _buffer.size()
	_sounds[key] = sound

func _build_sounds() -> void:
	_rng.seed = 17017
	for cls in SHOTS.size():
		var recipe: Array = SHOTS[cls]
		var duration: float = recipe[0]
		var hz: float = recipe[1]
		_begin(duration)
		_noise(0, 0.019, 3.1, 1200, recipe[2], 4.0, 0.00015)
		_noise(0, duration * 0.61, 2.4, 150, recipe[2] * 0.50, 7.0)
		_noise(0.006, duration, 1.2, 48, 610, 4.8)
		_sweep(0, duration * 0.57, 1.45, hz, hz * 2.6, 6.0, 0.043)
		_sweep(0.006, duration * 0.84, 0.54, hz * 0.67, hz * 0.6, 6.0, 0.018)
		_metal(recipe[3], 0.65 if cls in [2, 4] else 0.28)
		if cls in [2, 4]:
			_noise(recipe[3] - 0.08, 0.11, 0.45, 870, 5400, 1.3, 0.03)
			_metal(recipe[3] + 0.11, 0.44)
		_store("shot%d" % cls, true)
	_begin(0.18)
	_noise(0, 0.023, 3.0, 1200, 8300, 6.0)
	_noise(0, 0.12, 1.1, 90, 1900, 7.0)
	_sweep(0, 0.076, 0.80, 175, 260, 7.0, 0.025)
	_metal(0.031, 0.21)
	_store("pistol", true)
	_begin(0.29)
	_noise(0, 0.028, 3.6, 750, 6800, 7.0)
	_noise(0, 0.22, 1.9, 70, 1270, 6.0)
	_sweep(0, 0.15, 1.1, 108, 200, 6.0, 0.02)
	_metal(0.061, 0.26)
	_store("heavy_pistol", true)
	_begin(0.08)
	_metal(0, 0.84)
	_store("click")
	_begin(0.33)
	_metal(0)
	_noise(0.06, 0.23, 0.7, 180, 6800, 2.5, 0.042)
	_metal(0.21, 0.51)
	_store("eject")
	_begin(0.29)
	_metal(0, 1.4)
	_sweep(0, 0.115, 0.84, 240, 280)
	_metal(0.113, 1.23)
	_store("latch")
	_begin(0.16)
	_noise(0, 0.11, 1.5, 110, 6300)
	_sweep(0, 0.135, 0.65, 160, 240, 4, 0.12)
	_store("hit")
	_begin(.42)
	_noise(0, .23, 1.51, 65, 1100, 3.8, .009)
	_sweep(.015, .35, 1.13, 118, -64, 3.2, .08, .021)
	_store("grab")
	_begin(.42)
	_noise(0, .09, 2.15, 350, 6900, 5.2, .001)
	_noise(.08, .13, 1.27, 540, 5200, 4.1, .007)
	_sweep(0, .32, .91, 87, -32, 4.1, .041, .005)
	_store("arm_break")
	_begin(1.54)
	_noise(0, 1.50, 1.13, 70, 680, 1.1, .16)
	_sweep(.06, 1.38, .68, 61, 58, 1.4, .027, .18)
	_sweep(.25, .48, .54, 271, -26, 1.7, .016, .05)
	_sweep(.25, .43, .30, 388, -35, 1.65, .025, .04)
	_metal(.02, .75)
	_metal(.21, .29)
	_store("departure", true)
	_begin(0.14)
	_noise(0, 0.045, 1.54, 260, 4150, 4.4, 0.0007)
	_noise(0.011, 0.068, 0.63, 850, 3600, 3.8, 0.004)
	_sweep(0, 0.11, 0.77, 146, 188, 4.5, 0.035)
	_sweep(0.012, 0.105, 0.34, 785, -64, 4.0, 0.012)
	_store("kill")
	_begin(0.27)
	_sweep(0, 0.14, 0.72, 462, -47, 3.8, 0.012)
	_noise(0.006, 0.053, 0.55, 1520, 5800, 3.3, 0.004)
	_sweep(0.052, 0.17, 0.68, 708, -51, 4.0, 0.018)
	_store("chain")
	_begin(0.35)
	_sweep(0, 0.18, 0.91, 222, 113, 4.3, 0.016)
	_noise(0, 0.105, 1.10, 410, 5700, 3.7)
	_sweep(0.022, 0.19, 0.48, 528, -101, 2.8, 0.009)
	_sweep(0.070, 0.24, 0.69, 862, -146, 3.2, 0.011)
	_sweep(0.100, 0.22, 0.43, 1195, -63, 4.5, 0.008)
	_store("surge")
	_begin(0.45)
	_noise(0, 0.34, 1.3, 80, 1050)
	_sweep(0, 0.34, 1.25, 47, 134, 5, 0.034)
	_sweep(0.135, 0.23, 0.65, 63, 54)
	_store("hurt")
	_begin(0.42)
	_sweep(0, 0.39, 0.6, 1240, -865, 5.3, 0.004)
	_noise(0, 0.14, 0.43, 2100, 7300)
	_store("pickup", true)
	_begin(1.3)
	_metal(0, 1.5)
	_noise(0.08, 0.89, 0.92, 130, 1300, 0.8, 0.13)
	_sweep(0.08, 0.91, 0.48, 185, -118, 0.65, 0.027, 0.11)
	_noise(0.19, 0.75, 0.51, 1250, 6300, 0.8, 0.05)
	_metal(0.92, 1.7)
	_sweep(0.92, 0.31, 1.1, 60, 135)
	_store("gate", true)
	_begin(0.67)
	_noise(0, 0.125, 1.15, 700, 7500)
	_sweep(0.02, 0.49, 0.42, 618, -225, 1.85, 0.004, 0.015)
	_sweep(0.02, 0.49, 0.17, 1195, -438, 1.85, 0.008, 0.015)
	_store("alert", true)
	_begin(0.34)
	_metal(0, 0.56)
	_noise(0.043, 0.25, 0.84, 260, 3900, 2.65, 0.035)
	_store("throw")
	_begin(1.15)
	_noise(0, 0.055, 2.2, 320, 8700, 5.2, 0.0007)
	_noise(0, 0.68, 2.8, 46, 1560, 5.1, 0.001)
	_sweep(0, 0.77, 1.9, 44, 99, 5.4, 0.029)
	_noise(0.084, 1.02, 0.93, 330, 3820, 4.9, 0.014)
	_metal(0.15, 0.40)
	_metal(0.235, 0.20)
	_store("explosion", true)
	_begin(0.81)
	_noise(0, 0.62, 1.76, 105, 1930, 2.4, 0.055)
	_sweep(0.021, 0.64, 1.03, 57, 123, 2.25, 0.15, 0.044)
	_noise(0.19, 0.57, 1.26, 210, 3170, 2.9, 0.023)
	_sweep(0.27, 0.45, 0.61, 110, -53, 2.8, 0.13, 0.025)
	_store("absorb", true)
	_begin(1.18)
	_sweep(0, 1.15, 0.99, 121, -84, 0.04, 0.09, 0.26)
	_noise(0, 1.16, 0.9, 95, 980, 0.04, 0.35)
	_store("warning")
	_begin(1.12)
	_sweep(0, 0.94, 1.8, 41, 126, 6.2, 0.026)
	_noise(0, 0.95, 2.1, 52, 1020, 4.3)
	_noise(0.062, 0.93, 1.05, 480, 4780, 4.3)
	_store("smash", true)
	_begin(1.49)
	_sweep(0, 1.46, 1.3, 42, 172, 2.0, 0.017)
	_noise(0, 1.41, 1.0, 40, 750, 3.5)
	_store("over", true)
	_begin(4.0)
	_noise(0, 4.0, 0.59, 48, 345, 0.15, 0.48)
	_noise(0.34, 3.65, 0.26, 155, 1760, 0.1, 1.35)
	_sweep(0, 4, 0.16, 53, -4, 0.15, 0.005, 0.23)
	_store("air", false, true)
	_buffer.clear()
	_rng.randomize()
