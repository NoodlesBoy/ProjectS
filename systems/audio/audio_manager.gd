extends Node

const SAMPLE_RATE: int = 22050
const SFX_POOL_SIZE: int = 8
const UI_POOL_SIZE: int = 2
const XP_PICKUP_MIN_INTERVAL_MS: int = 45
const XP_COMBO_RESET_MS: int = 650
const ENEMY_DIE_MIN_INTERVAL_MS: int = 38

const BGM_TRACK_PATHS: Dictionary = {
	"menu": "res://assets/audio/bgm_menu.wav",
	"combat_rd": "res://assets/audio/bgm_combat_rd.wav",
	"boss_neo": "res://assets/audio/bgm_boss_neo.wav",
	"combat_danang": "res://assets/audio/bgm_combat_danang.wav",
	"boss_danang": "res://assets/audio/bgm_boss_danang.wav",
	"combat_mekong": "res://assets/audio/bgm_combat_mekong.wav",
	"combat_market": "res://assets/audio/bgm_combat_market.wav",
	"combat_night_city": "res://assets/audio/bgm_combat_night_city.wav",
	"combat_ip_lair": "res://assets/audio/bgm_combat_ip_lair.wav",
	"boss_finale": "res://assets/audio/bgm_boss_finale.wav"
}

var _sfx_pool: Array[AudioStreamPlayer] = []
var _ui_pool: Array[AudioStreamPlayer] = []
var _sfx_next_index: int = 0
var _ui_next_index: int = 0
var _clips: Dictionary = {}

var _bgm_player: AudioStreamPlayer = null
var _bgm_tracks: Dictionary = {}
var _current_bgm_id: String = ""

var _last_xp_play_ms: int = -1000
var _xp_combo_count: int = 0
var _last_enemy_die_ms: int = -1000
var _audio_played: bool = false
var _last_audio_play_ms: int = 0
var _sfx_muted: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_pools()
	_generate_all_clips()
	_build_bgm_tracks()
	_sync_initial_volume_settings()


func _exit_tree() -> void:
	var had_stream: bool = not _current_bgm_id.is_empty()
	var recently_played: bool = _audio_played and (Time.get_ticks_msec() - _last_audio_play_ms) < 500
	_current_bgm_id = ""
	AudioServer.lock()
	var mix_epoch_before: float = float(Time.get_ticks_usec()) * 0.000001 - AudioServer.get_time_since_last_mix()
	if _bgm_player != null and is_instance_valid(_bgm_player):
		if _bgm_player.playing or _bgm_player.stream != null or _bgm_player.has_stream_playback():
			had_stream = true
		_bgm_player.stop()
		_bgm_player.stream = null
	for p_var: Variant in _sfx_pool:
		if p_var != null and is_instance_valid(p_var) and p_var is AudioStreamPlayer:
			var p: AudioStreamPlayer = p_var as AudioStreamPlayer
			if p.playing or p.stream != null or p.has_stream_playback():
				had_stream = true
			p.stop()
			p.stream = null
	for p_var: Variant in _ui_pool:
		if p_var != null and is_instance_valid(p_var) and p_var is AudioStreamPlayer:
			var p: AudioStreamPlayer = p_var as AudioStreamPlayer
			if p.playing or p.stream != null or p.has_stream_playback():
				had_stream = true
			p.stop()
			p.stream = null
	AudioServer.unlock()
	_clips.clear()
	_bgm_tracks.clear()
	if had_stream or recently_played:
		# Wait deterministically until AudioServer's mix thread completes at least one mix cycle
		# after stop() + stream = null so active AudioStreamPlayback/AudioStreamWAV refs are reaped.
		var start_ms: int = Time.get_ticks_msec()
		while Time.get_ticks_msec() - start_ms < 300:
			OS.delay_msec(5)
			var cur_mix_epoch: float = float(Time.get_ticks_usec()) * 0.000001 - AudioServer.get_time_since_last_mix()
			if cur_mix_epoch > mix_epoch_before + 0.001:
				AudioServer.lock()
				AudioServer.unlock()
				break


func _build_pools() -> void:
	var music_bus: StringName = _resolve_bus_name(&"Music")
	var sfx_bus: StringName = _resolve_bus_name(&"SFX")
	var ui_bus: StringName = _resolve_bus_name(&"UI")

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BGMPlayer"
	_bgm_player.bus = music_bus
	_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_player.volume_db = -9.0
	add_child(_bgm_player)

	for i: int in range(SFX_POOL_SIZE):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "SFXPlayer_%d" % i
		player.bus = sfx_bus
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_sfx_pool.append(player)

	for i: int in range(UI_POOL_SIZE):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "UIPlayer_%d" % i
		player.bus = ui_bus
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_ui_pool.append(player)


func _resolve_bus_name(preferred: StringName) -> StringName:
	if AudioServer.get_bus_index(preferred) >= 0:
		return preferred
	return &"Master"


func _sync_initial_volume_settings() -> void:
	if has_node("/root/CampaignProgress"):
		var progress: Node = get_node("/root/CampaignProgress")
		var settings_variant: Variant = progress.get("settings")
		if settings_variant is Dictionary:
			apply_volume_settings(settings_variant as Dictionary)


func play_bgm(track_id: String) -> void:
	if track_id.is_empty():
		stop_bgm()
		return
	if _bgm_player == null:
		return
	if _current_bgm_id == track_id and _bgm_player.playing:
		return

	var stream: AudioStream = _resolve_bgm_stream(track_id)
	if stream == null:
		return

	_current_bgm_id = track_id
	_bgm_player.stream = stream
	_bgm_player.play()
	_audio_played = true
	_last_audio_play_ms = Time.get_ticks_msec()


func stop_bgm() -> void:
	_current_bgm_id = ""
	if _bgm_player != null and _bgm_player.playing:
		_bgm_player.stop()


func get_current_bgm_id() -> String:
	return _current_bgm_id


func _resolve_bgm_stream(track_id: String) -> AudioStream:
	if BGM_TRACK_PATHS.has(track_id):
		var mapped_path: String = str(BGM_TRACK_PATHS[track_id])
		if ResourceLoader.exists(mapped_path):
			var s_mapped := load(mapped_path) as AudioStream
			if s_mapped != null:
				_configure_bgm_loop(s_mapped)
				return s_mapped
	var ogg_path: String = "res://assets/audio/bgm_%s.ogg" % track_id
	var wav_path: String = "res://assets/audio/bgm_%s.wav" % track_id
	if ResourceLoader.exists(ogg_path):
		var s_ogg := load(ogg_path) as AudioStream
		if s_ogg != null:
			_configure_bgm_loop(s_ogg)
			return s_ogg
	if ResourceLoader.exists(wav_path):
		var s_wav := load(wav_path) as AudioStream
		if s_wav != null:
			_configure_bgm_loop(s_wav)
			return s_wav
	if _bgm_tracks.has(track_id):
		return _bgm_tracks[track_id] as AudioStream
	return null


func _configure_bgm_loop(stream: AudioStream) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		if wav.loop_begin < 0:
			wav.loop_begin = 0
		if wav.loop_end <= 0:
			wav.loop_end = maxi(1, int(round(wav.get_length() * float(wav.mix_rate))))


func play_sfx(sfx_name: String, pitch_variance: float = 0.08) -> void:
	if not _clips.has(sfx_name):
		return

	var pitch: float = 1.0
	var volume_db: float = 0.0
	var now_ms: int = Time.get_ticks_msec()

	if sfx_name == "xp_pickup":
		if now_ms - _last_xp_play_ms < XP_PICKUP_MIN_INTERVAL_MS:
			return
		if now_ms - _last_xp_play_ms <= XP_COMBO_RESET_MS:
			_xp_combo_count = mini(_xp_combo_count + 1, 10)
		else:
			_xp_combo_count = 0
		_last_xp_play_ms = now_ms
		pitch = 1.0 + float(_xp_combo_count) * 0.036 + randf_range(-0.015, 0.015)
		volume_db = -4.0
	elif sfx_name == "enemy_die":
		if now_ms - _last_enemy_die_ms < ENEMY_DIE_MIN_INTERVAL_MS:
			return
		_last_enemy_die_ms = now_ms
		if pitch_variance > 0.0:
			pitch = 1.0 + randf_range(-pitch_variance, pitch_variance)
		volume_db = -2.5
	else:
		if pitch_variance > 0.0:
			pitch = 1.0 + randf_range(-pitch_variance, pitch_variance)
		if sfx_name == "enemy_hit" or sfx_name == "crowbar_hit":
			volume_db = -2.0
		elif sfx_name == "crowbar_swing":
			volume_db = -3.0
		elif sfx_name == "electric_cleave":
			volume_db = -1.5
		elif sfx_name == "enemy_shoot":
			volume_db = -4.0
		elif sfx_name == "chest_fanfare":
			volume_db = 4.0
		elif sfx_name == "chest_buildup":
			volume_db = 1.5
		elif sfx_name == "chest_unlock":
			volume_db = 1.5
		elif sfx_name == "chest_reel_tick":
			volume_db = -2.5
		elif sfx_name == "chest_claim":
			volume_db = 2.0
		elif sfx_name == "s_pen_fire":
			volume_db = -3.0
		elif sfx_name == "drone_fire":
			volume_db = -4.5
		elif sfx_name == "parry_deflect":
			volume_db = 1.0
		elif sfx_name == "chip_restore":
			volume_db = 1.5

	var player: AudioStreamPlayer = _acquire_player(_sfx_pool, true)
	if player == null:
		return
	var stream: AudioStream = _clips[sfx_name] as AudioStream
	if stream == null:
		return
	player.stream = stream
	player.pitch_scale = clampf(pitch, 0.5, 2.0)
	player.volume_db = volume_db
	player.play()
	_audio_played = true
	_last_audio_play_ms = Time.get_ticks_msec()


func play_sfx_pitched(sfx_name: String, pitch: float, volume_offset_db: float = 0.0) -> void:
	if not _clips.has(sfx_name):
		return
	var player: AudioStreamPlayer = _acquire_player(_sfx_pool, true)
	if player == null:
		return
	var stream: AudioStream = _clips[sfx_name] as AudioStream
	if stream == null:
		return
	var base_db: float = -2.5 if sfx_name == "chest_reel_tick" else 0.0
	player.stream = stream
	player.pitch_scale = clampf(pitch, 0.5, 2.0)
	player.volume_db = base_db + volume_offset_db
	player.play()
	_audio_played = true
	_last_audio_play_ms = Time.get_ticks_msec()


func stop_sfx(sfx_name: String) -> void:
	if not _clips.has(sfx_name):
		return
	var target: AudioStream = _clips[sfx_name] as AudioStream
	if target == null:
		return
	for p: AudioStreamPlayer in _sfx_pool:
		if is_instance_valid(p) and p.playing and p.stream == target:
			p.stop()


func play_ui(sfx_name: String) -> void:
	if not _clips.has(sfx_name):
		return
	var player: AudioStreamPlayer = _acquire_player(_ui_pool, false)
	if player == null:
		return
	var stream: AudioStream = _clips[sfx_name] as AudioStream
	if stream == null:
		return
	player.stream = stream
	player.pitch_scale = 1.0 + randf_range(-0.02, 0.02)
	player.volume_db = -3.0 if sfx_name == "ui_hover" else -1.5
	player.play()
	_audio_played = true
	_last_audio_play_ms = Time.get_ticks_msec()


func apply_volume_settings(settings: Dictionary) -> void:
	_sfx_muted = _resolve_sfx_muted(settings)
	_set_bus_linear_volume(&"Master", _safe_linear_vol(settings, "master_vol", 0.85))
	_set_bus_linear_volume(&"Music", _safe_linear_vol(settings, "music_vol", 0.70))
	_set_bus_linear_volume(&"SFX", _safe_linear_vol(settings, "sfx_vol", 0.85), _sfx_muted)
	_set_bus_linear_volume(&"UI", _safe_linear_vol(settings, "ui_vol", 0.85))


func is_sfx_muted() -> bool:
	return _sfx_muted


func _resolve_sfx_muted(settings: Dictionary) -> bool:
	if settings.has("sfx_muted"):
		var raw: Variant = settings.get("sfx_muted", false)
		return raw as bool if typeof(raw) == TYPE_BOOL else false
	if has_node("/root/CampaignProgress"):
		var cp: Node = get_node("/root/CampaignProgress")
		var cp_settings: Variant = cp.get("settings")
		if cp_settings is Dictionary and (cp_settings as Dictionary).has("sfx_muted"):
			var cp_raw: Variant = (cp_settings as Dictionary).get("sfx_muted", false)
			if typeof(cp_raw) == TYPE_BOOL:
				return cp_raw as bool
	return _sfx_muted


func _safe_linear_vol(settings: Dictionary, key: String, fallback: float) -> float:
	var raw: Variant = settings.get(key, fallback)
	if typeof(raw) == TYPE_FLOAT or typeof(raw) == TYPE_INT:
		return float(raw)
	return fallback


func _set_bus_linear_volume(bus_name: StringName, linear_val: float, force_mute: bool = false) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	if is_nan(linear_val) or not is_finite(linear_val):
		linear_val = 0.0
	var clamped: float = clampf(linear_val, 0.0, 1.0)
	if clamped <= 0.001:
		AudioServer.set_bus_mute(idx, true)
		AudioServer.set_bus_volume_db(idx, -80.0)
	else:
		AudioServer.set_bus_mute(idx, force_mute)
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped))


func _acquire_player(pool: Array[AudioStreamPlayer], is_sfx: bool) -> AudioStreamPlayer:
	if pool.is_empty():
		return null
	for p: AudioStreamPlayer in pool:
		if not p.playing:
			return p
	# All voices busy: cap at pool size by recycling round-robin.
	var idx: int = _sfx_next_index if is_sfx else _ui_next_index
	var chosen: AudioStreamPlayer = pool[idx % pool.size()]
	if is_sfx:
		_sfx_next_index = (idx + 1) % pool.size()
	else:
		_ui_next_index = (idx + 1) % pool.size()
	return chosen


func _load_sfx_or_fallback(candidates: Array[String], fallback: AudioStreamWAV) -> AudioStream:
	for path: String in candidates:
		if ResourceLoader.exists(path):
			var loaded := load(path) as AudioStream
			if loaded != null:
				return loaded
	return fallback


func _generate_all_clips() -> void:
	_clips["crowbar_swing"] = _load_sfx_or_fallback(
		["res://assets/audio/sfx_crowbar_swing.ogg", "res://assets/audio/sfx_crowbar_swing.wav"],
		_make_crowbar_swing()
	)
	var hit_stream: AudioStream = _load_sfx_or_fallback(
		["res://assets/audio/sfx_crowbar_hit.ogg", "res://assets/audio/sfx_crowbar_hit.wav", "res://assets/audio/sfx_enemy_hit.wav"],
		_make_enemy_hit()
	)
	_clips["enemy_hit"] = hit_stream
	_clips["crowbar_hit"] = hit_stream

	_clips["electric_cleave"] = _load_sfx_or_fallback(
		["res://assets/audio/sfx_electric_cleave.ogg", "res://assets/audio/sfx_electric_cleave.wav"],
		_make_electric_cleave()
	)
	_clips["enemy_die"] = _load_sfx_or_fallback(
		["res://assets/audio/sfx_enemy_die.ogg", "res://assets/audio/sfx_enemy_die.wav"],
		_make_enemy_die()
	)
	var hurt_stream: AudioStream = _load_sfx_or_fallback(
		["res://assets/audio/sfx_player_hurt.ogg", "res://assets/audio/sfx_player_hurt.wav", "res://assets/audio/sfx_player_hit.wav"],
		_make_player_hit()
	)
	_clips["player_hit"] = hurt_stream
	_clips["player_hurt"] = hurt_stream

	_clips["enemy_shoot"] = _load_sfx_or_fallback(
		["res://assets/audio/sfx_enemy_shoot.ogg", "res://assets/audio/sfx_enemy_shoot.wav"],
		_make_enemy_shoot()
	)
	_clips["xp_pickup"] = _load_sfx_or_fallback(
		["res://assets/audio/sfx_xp_pickup.ogg", "res://assets/audio/sfx_xp_pickup.wav"],
		_make_xp_pickup()
	)
	_clips["level_up"] = _load_sfx_or_fallback(
		["res://assets/audio/sfx_level_up.ogg", "res://assets/audio/sfx_level_up.wav"],
		_make_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.085, 0.34, 0.45)
	)
	var perm_stream: AudioStream = _load_sfx_or_fallback(
		["res://assets/audio/sfx_permanent_unlock.ogg", "res://assets/audio/sfx_permanent_unlock.wav", "res://assets/audio/sfx_perm_upgrade.wav"],
		_make_perm_upgrade()
	)
	_clips["perm_upgrade"] = perm_stream
	_clips["permanent_unlock"] = perm_stream

	_clips["beacon_alert"] = _load_sfx_or_fallback(
		["res://assets/audio/sfx_beacon_alert.ogg", "res://assets/audio/sfx_beacon_alert.wav"],
		_make_beacon_alert()
	)
	_clips["ui_click"] = _load_sfx_or_fallback(
		["res://assets/audio/sfx_ui_click.ogg", "res://assets/audio/sfx_ui_click.wav"],
		_make_ui_click()
	)
	_clips["ui_hover"] = _load_sfx_or_fallback(
		["res://assets/audio/sfx_ui_hover.ogg", "res://assets/audio/sfx_ui_hover.wav"],
		_make_ui_hover()
	)
	_clips["victory"] = _load_sfx_or_fallback(
		["res://assets/audio/sfx_victory.ogg", "res://assets/audio/sfx_victory.wav"],
		_make_arpeggio([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.11, 0.48, 0.42)
	)
	_clips["defeat"] = _load_sfx_or_fallback(
		["res://assets/audio/sfx_defeat.ogg", "res://assets/audio/sfx_defeat.wav"],
		_make_arpeggio([440.0, 392.0, 349.23, 293.66], 0.14, 0.45, 0.40)
	)
	_clips["neo_telegraph"] = _load_sfx_or_fallback(
		["res://assets/audio/neo_telegraph.wav", "res://assets/audio/sfx_neo_telegraph.ogg", "res://assets/audio/sfx_neo_telegraph.wav"],
		_make_neo_telegraph()
	)
	_clips["neo_dash"] = _load_sfx_or_fallback(
		["res://assets/audio/neo_dash.wav", "res://assets/audio/sfx_neo_dash.ogg", "res://assets/audio/sfx_neo_dash.wav"],
		_make_neo_dash()
	)
	_clips["neo_pacify"] = _load_sfx_or_fallback(
		["res://assets/audio/neo_pacify.wav", "res://assets/audio/sfx_neo_pacify.ogg", "res://assets/audio/sfx_neo_pacify.wav"],
		_make_arpeggio([392.0, 493.88, 587.33, 783.99], 0.10, 0.42, 0.36)
	)
	_clips["item_acquire_rise"] = _make_item_acquire_rise()
	_clips["item_evolve_pulse"] = _make_item_evolve_pulse()
	_clips["item_acquire_fanfare"] = _make_arpeggio([523.25, 659.25, 783.99, 987.77, 1046.5], 0.075, 0.44, 0.46)
	_clips["chest_buildup"] = _make_chest_buildup()
	_clips["chest_unlock"] = _make_chest_unlock()
	_clips["chest_reel_tick"] = _make_chest_reel_tick()
	_clips["chest_fanfare"] = _make_chest_fanfare()
	_clips["chest_claim"] = _make_chest_claim()
	_clips["boss_warning"] = _make_boss_warning()
	_clips["s_pen_fire"] = _make_s_pen_fire()
	_clips["drone_fire"] = _make_drone_fire()
	_clips["parry_deflect"] = _make_parry_deflect()
	_clips["chip_restore"] = _make_chip_restore()


func _make_item_acquire_rise() -> AudioStreamWAV:
	var duration: float = 0.62
	var total: int = int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var phase1: float = 0.0
	var phase2: float = 0.0
	for i: int in range(total):
		var t: float = float(i) / float(SAMPLE_RATE)
		var prog: float = t / duration
		var freq: float = lerpf(330.0, 920.0, prog * prog)
		phase1 += TAU * freq / float(SAMPLE_RATE)
		phase2 += TAU * (freq * 1.5) / float(SAMPLE_RATE)
		var env: float = sin(prog * PI) * (0.45 + 0.55 * prog)
		var shimmer: float = 0.7 + 0.3 * sin(TAU * 14.0 * t)
		samples[i] = (sin(phase1) * 0.65 + sin(phase2) * 0.35) * env * shimmer * 0.36
	return _create_wav_from_samples(samples)


func _make_item_evolve_pulse() -> AudioStreamWAV:
	# Accelerating Pokemon-style two-tone evolution pulse over 4.05s (3x longer)
	var duration: float = 4.05
	var total: int = int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var phase: float = 0.0
	var toggle_t: float = 0.0
	var high_tone: bool = false
	for i: int in range(total):
		var t: float = float(i) / float(SAMPLE_RATE)
		var prog: float = t / duration
		var step_dur: float = lerpf(0.34, 0.055, prog * prog)
		toggle_t += 1.0 / float(SAMPLE_RATE)
		if toggle_t >= step_dur:
			toggle_t -= step_dur
			high_tone = not high_tone
		var base_f: float = lerpf(392.0, 784.0, prog)
		var freq: float = base_f * (1.26 if high_tone else 1.0)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = minf(1.0, prog * 10.0) * (1.0 - maxf(0.0, (prog - 0.94) / 0.06))
		var pulse_env: float = 0.55 + 0.45 * sin(clampf(toggle_t / maxf(step_dur, 0.01), 0.0, 1.0) * PI)
		samples[i] = (sin(phase) * 0.72 + sin(phase * 2.0) * 0.28) * env * pulse_env * 0.32
	return _create_wav_from_samples(samples)


func _make_chest_buildup() -> AudioStreamWAV:
	# Multi-layered 6.0s suspenseful cyberpunk riser:
	# 0.0-2.0s: Sub-bass heartbeat pulse + metallic lock charge
	# 2.0-5.88s: Accelerating snare drumroll + 2-octave rising arpeggio + tension sweep
	# 5.88-6.0s: Dramatic micro-silence breath right before the reveal drop
	var duration: float = 6.0
	var total: int = int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var notes: Array[float] = [261.63, 311.13, 392.0, 466.16, 523.25, 622.25, 783.99, 932.33, 1046.5]
	var phase: float = 0.0
	var sub_phase: float = 0.0
	var sweep_phase: float = 0.0
	var step_t: float = 0.0
	var note_idx: int = 0
	var snare_t: float = 0.0
	var beat_t: float = 0.0
	for i: int in range(total):
		var t: float = float(i) / float(SAMPLE_RATE)
		var prog: float = t / duration
		var dt: float = 1.0 / float(SAMPLE_RATE)

		# Accelerating arpeggio
		var step_dur: float = lerpf(0.18, 0.048, prog * prog)
		step_t += dt
		if step_t >= step_dur:
			step_t -= step_dur
			note_idx = (note_idx + 1) % notes.size()
		var oct_boost: float = 1.0 + 0.65 * (prog * prog)
		var freq: float = notes[note_idx] * oct_boost
		phase += TAU * freq * dt
		var pluck: float = exp(-4.5 * (step_t / maxf(step_dur, 0.01)))
		var arp_sig: float = (sin(phase) * 0.55 + (1.0 if sin(phase) >= 0.0 else -1.0) * 0.22 + sin(phase * 2.0) * 0.23) * pluck

		# Sub-bass heartbeat (accelerating thump in Phase 1 -> steady drive in Phase 2)
		var beat_dur: float = lerpf(0.48, 0.19, prog)
		beat_t += dt
		if beat_t >= beat_dur:
			beat_t -= beat_dur
		var sub_f: float = lerpf(92.0, 48.0, minf(1.0, beat_t * 8.0)) * (1.0 + 0.22 * prog)
		sub_phase += TAU * sub_f * dt
		var sub_env: float = exp(-beat_t * 9.5)
		var sub_sig: float = sin(sub_phase) * sub_env * (0.48 + 0.22 * prog)

		# Accelerating snare drumroll from t=1.9s -> 5.88s
		var snare_sig: float = 0.0
		if t >= 1.9 and t < 5.88:
			var sp: float = (t - 1.9) / 3.98
			var snare_dur: float = lerpf(0.16, 0.042, sp * sp)
			snare_t += dt
			if snare_t >= snare_dur:
				snare_t -= snare_dur
			var noise: float = fmod(sin(float(i) * 12.9898 + 78.233) * 43758.5453, 1.0) * 2.0 - 1.0
			var snare_env: float = exp(-snare_t * 34.0) * (0.25 + 0.75 * sp)
			snare_sig = noise * snare_env * 0.34

		# Tension riser sweep (climbs sharply in last 2s)
		var sweep_f: float = lerpf(180.0, 1480.0, pow(prog, 2.4))
		sweep_phase += TAU * sweep_f * dt
		var sweep_sig: float = sin(sweep_phase) * (0.06 + 0.22 * pow(prog, 2.0))

		# Clean breath gap at 5.88..6.0s so reveal drop slams in
		var master_env: float = minf(1.0, t * 14.0)
		if t >= 5.88:
			master_env *= maxf(0.0, 1.0 - (t - 5.88) / 0.08)
		samples[i] = clampf((arp_sig * (0.24 + 0.34 * prog) + sub_sig + snare_sig + sweep_sig) * master_env * 0.58, -0.95, 0.95)
	return _create_wav_from_samples(samples)


func _make_chest_unlock() -> AudioStreamWAV:
	# Crisp metallic chest-latch pop + upward energy burst when reel starts (0.28s)
	var duration: float = 0.28
	var total: int = int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var p1: float = 0.0
	var p2: float = 0.0
	for i: int in range(total):
		var t: float = float(i) / float(SAMPLE_RATE)
		var prog: float = t / duration
		var dt: float = 1.0 / float(SAMPLE_RATE)
		var f1: float = lerpf(420.0, 1180.0, pow(prog, 0.6))
		var f2: float = f1 * 1.5
		p1 += TAU * f1 * dt
		p2 += TAU * f2 * dt
		var click_noise: float = (fmod(sin(float(i) * 19.13) * 19381.7, 1.0) * 2.0 - 1.0) * exp(-t * 48.0) * 0.45
		var tone: float = (sin(p1) * 0.6 + sin(p2) * 0.4) * exp(-t * 10.5)
		samples[i] = clampf((click_noise + tone) * 0.65, -0.95, 0.95)
	return _create_wav_from_samples(samples)


func _make_chest_reel_tick() -> AudioStreamWAV:
	# High-tech slot-machine icon flip tick (0.048s)
	var duration: float = 0.048
	var total: int = int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var p: float = 0.0
	for i: int in range(total):
		var t: float = float(i) / float(SAMPLE_RATE)
		var dt: float = 1.0 / float(SAMPLE_RATE)
		var f: float = lerpf(1350.0, 820.0, minf(1.0, t / duration))
		p += TAU * f * dt
		var click: float = (fmod(sin(float(i) * 31.7) * 9182.3, 1.0) * 2.0 - 1.0) * exp(-t * 90.0) * 0.35
		var ping: float = (sin(p) * 0.72 + sin(p * 2.0) * 0.28) * exp(-t * 58.0)
		samples[i] = clampf((click + ping) * 0.62, -0.95, 0.95)
	return _create_wav_from_samples(samples)


func _make_chest_fanfare() -> AudioStreamWAV:
	# Explosive 2.8s reward drop: sub-bass boom + triumphant synth-brass fanfare + cascading crystal coin chimes
	var duration: float = 2.8
	var total: int = int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(total)
	# Heroic ascending fanfare: C5 -> E5 -> G5 -> C6 -> B5 -> C6 -> E6 -> G6 (held)
	var melody: Array[float] = [523.25, 659.25, 783.99, 1046.50, 987.77, 1046.50, 1318.51, 1567.98]
	var coin_notes: Array[float] = [2093.0, 2637.02, 3135.96, 3520.0, 4186.01, 3135.96, 4186.01]
	var phase: float = 0.0
	var harm_phase: float = 0.0
	var bass_phase: float = 0.0
	var c1: float = 0.0
	var c2: float = 0.0
	var c3: float = 0.0
	var c4: float = 0.0
	var coin_phase: float = 0.0
	for i: int in range(total):
		var t: float = float(i) / float(SAMPLE_RATE)
		var prog: float = t / duration
		var dt: float = 1.0 / float(SAMPLE_RATE)

		# Impact boom + sparkle burst at t=0
		var sub_f: float = lerpf(135.0, 44.0, minf(1.0, t * 7.5))
		bass_phase += TAU * sub_f * dt
		var boom: float = sin(bass_phase) * exp(-t * 7.5) * 0.70
		var burst_noise: float = (fmod(sin(float(i) * 17.31) * 31415.9, 1.0) * 2.0 - 1.0) * exp(-t * 22.0) * 0.32

		# Heroic brass-synth lead
		var step_len: float = 0.135
		var m_idx: int = mini(melody.size() - 1, int(t / step_len))
		var m_local: float = fmod(t, step_len) if m_idx < melody.size() - 1 else (t - float(melody.size() - 1) * step_len)
		var note_f: float = melody[m_idx] * (1.0 + 0.004 * sin(t * 28.0))
		phase += TAU * note_f * dt
		harm_phase += TAU * (note_f * 0.5) * dt
		var lead_env: float = minf(1.0, m_local * 45.0) * (exp(-m_local * 3.8) if m_idx < melody.size() - 1 else exp(-m_local * 1.45))
		var sq_lead: float = 1.0 if sin(phase) >= 0.0 else -1.0
		var lead: float = (sin(phase) * 0.50 + sq_lead * 0.24 + sin(phase * 2.0) * 0.18 + sin(harm_phase) * 0.22) * lead_env

		# Warm Cmaj9 triumphant pad
		c1 += TAU * 261.63 * dt
		c2 += TAU * 329.63 * dt
		c3 += TAU * 392.00 * dt
		c4 += TAU * 587.33 * dt
		var pad_env: float = minf(1.0, t * 14.0) * exp(-maxf(0.0, t - 1.1) * 1.25)
		var pad: float = (sin(c1) + sin(c2) + sin(c3) + sin(c4) * 0.7) * 0.21 * pad_env

		# Cascading coin & crystal chimes from t=0.32s -> 2.65s
		var coin_sig: float = 0.0
		if t >= 0.32 and t < 2.65:
			var ct: float = t - 0.32
			var c_step: float = 0.085
			var c_idx: int = int(ct / c_step) % coin_notes.size()
			var c_local: float = fmod(ct, c_step)
			coin_phase += TAU * coin_notes[c_idx] * dt
			var coin_fade: float = 1.0 - maxf(0.0, (t - 1.8) / 0.85)
			coin_sig = (sin(coin_phase) * 0.7 + sin(coin_phase * 2.0) * 0.3) * exp(-c_local * 26.0) * coin_fade * 0.24

		var tail_fade: float = 1.0 - maxf(0.0, (prog - 0.90) / 0.10)
		samples[i] = clampf((boom + burst_noise + lead * 0.68 + pad + coin_sig) * tail_fade * 0.82, -0.95, 0.95)
	return _create_wav_from_samples(samples)


func _make_chest_claim() -> AudioStreamWAV:
	# Satisfying crisp reward-claim chord & sparkle (0.42s)
	var duration: float = 0.42
	var total: int = int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.50, 1567.98]
	var p: float = 0.0
	for i: int in range(total):
		var t: float = float(i) / float(SAMPLE_RATE)
		var dt: float = 1.0 / float(SAMPLE_RATE)
		var idx: int = mini(notes.size() - 1, int(t / 0.055))
		var local_t: float = fmod(t, 0.055) if idx < notes.size() - 1 else (t - 0.22)
		p += TAU * notes[idx] * dt
		var env: float = exp(-local_t * 14.0) if idx < notes.size() - 1 else exp(-local_t * 7.5)
		samples[i] = clampf((sin(p) * 0.72 + sin(p * 2.0) * 0.28) * env * 0.52, -0.95, 0.95)
	return _create_wav_from_samples(samples)


func _build_bgm_tracks() -> void:
	_bgm_tracks["menu"] = _make_bgm_loop([146.83, 220.0, 293.66, 329.63], 4.0, 0.16, false)
	_bgm_tracks["combat_rd"] = _make_bgm_loop([110.0, 164.81, 220.0, 261.63], 4.0, 0.18, true)
	_bgm_tracks["boss_neo"] = _make_bgm_loop([98.0, 146.83, 196.0, 233.08], 4.0, 0.21, true)
	_bgm_tracks["combat_danang"] = _make_bgm_loop([130.81, 196.0, 246.94, 293.66], 4.0, 0.18, true)
	_bgm_tracks["boss_danang"] = _make_bgm_loop([110.0, 146.83, 196.0, 261.63], 4.0, 0.21, true)
	_bgm_tracks["combat_mekong"] = _make_bgm_loop([146.83, 220.0, 261.63, 293.66], 4.0, 0.18, true)
	_bgm_tracks["combat_market"] = _make_bgm_loop([164.81, 196.0, 246.94, 329.63], 4.0, 0.19, true)
	_bgm_tracks["combat_night_city"] = _make_bgm_loop([138.59, 207.65, 246.94, 329.63], 4.0, 0.19, true)
	_bgm_tracks["combat_ip_lair"] = _make_bgm_loop([174.61, 207.65, 261.63, 311.13], 4.0, 0.20, true)
	_bgm_tracks["boss_finale"] = _make_bgm_loop([110.0, 164.81, 220.0, 329.63], 4.0, 0.22, true)


func _make_bgm_loop(chord_freqs: Array[float], duration_sec: float, gain: float, energetic: bool) -> AudioStreamWAV:
	var total: int = int(SAMPLE_RATE * duration_sec)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(total)
	var beat_len: float = 0.5 if energetic else 1.0
	for i: int in range(total):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var bar_pos: float = fmod(sec, duration_sec) / duration_sec
		var pad: float = 0.0
		for n_idx: int in range(chord_freqs.size()):
			# Integer-aligned harmonic frequency relative to loop duration for zero-click wrap
			var target_f: float = chord_freqs[n_idx]
			var cycles: float = maxf(1.0, roundf(target_f * duration_sec))
			var exact_f: float = cycles / duration_sec
			pad += sin(TAU * exact_f * sec) * (0.42 / float(chord_freqs.size()))
		var beat_phase: float = fmod(sec, beat_len) / beat_len
		var pulse: float = exp(-beat_phase * (5.0 if energetic else 2.2))
		var bass_cycles: float = maxf(1.0, roundf(chord_freqs[0] * 0.5 * duration_sec))
		var bass_f: float = bass_cycles / duration_sec
		var bass: float = sin(TAU * bass_f * sec) * pulse * (0.38 if energetic else 0.22)
		var shimmer: float = sin(TAU * 4.0 * bar_pos) * 0.08 + 0.92
		samples[i] = (pad * shimmer + bass) * gain

	var wav: AudioStreamWAV = _create_wav_from_samples(samples)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total
	return wav


func _create_wav_from_samples(samples: PackedFloat32Array) -> AudioStreamWAV:
	var count: int = samples.size()
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	for i: int in range(count):
		var s: float = clampf(samples[i], -1.0, 1.0)
		var pcm: int = int(roundf(s * 32767.0))
		if pcm < 0:
			pcm += 65536
		bytes[i * 2] = pcm & 0xFF
		bytes[i * 2 + 1] = (pcm >> 8) & 0xFF

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _make_crowbar_swing() -> AudioStreamWAV:
	var duration: float = 0.13
	var total: int = int(SAMPLE_RATE * duration)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(total)
	var phase: float = 0.0
	var prev_noise: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 101
	for i: int in range(total):
		var t: float = float(i) / float(total)
		var env: float = sin(t * PI) * (1.0 - t * 0.35)
		var freq: float = lerpf(460.0, 150.0, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var raw_noise: float = rng.randf_range(-1.0, 1.0)
		var filtered: float = raw_noise * 0.35 + prev_noise * 0.65
		prev_noise = filtered
		samples[i] = (sin(phase) * 0.45 + filtered * 0.55) * env * 0.48
	return _create_wav_from_samples(samples)


func _make_enemy_hit() -> AudioStreamWAV:
	var duration: float = 0.095
	var total: int = int(SAMPLE_RATE * duration)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(total)
	var phase: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 202
	for i: int in range(total):
		var t: float = float(i) / float(total)
		var env: float = exp(-t * 9.0)
		var freq: float = lerpf(320.0, 90.0, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var click: float = rng.randf_range(-1.0, 1.0) * exp(-t * 28.0)
		samples[i] = (sin(phase) * 0.72 + click * 0.35) * env * 0.55
	return _create_wav_from_samples(samples)


func _make_electric_cleave() -> AudioStreamWAV:
	var duration: float = 0.19
	var total: int = int(SAMPLE_RATE * duration)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(total)
	var phase: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 277
	for i: int in range(total):
		var t: float = float(i) / float(total)
		var env: float = exp(-t * 7.5)
		var freq: float = lerpf(1180.0, 340.0, t) + sin(t * TAU * 9.0) * 140.0
		phase += TAU * freq / float(SAMPLE_RATE)
		var buzz: float = clampf(sin(phase) * 1.9, -1.0, 1.0)
		var crackle: float = rng.randf_range(-1.0, 1.0) * exp(-t * 10.0) * 0.35
		samples[i] = (buzz * 0.65 + crackle) * env * 0.46
	return _create_wav_from_samples(samples)


func _make_enemy_die() -> AudioStreamWAV:
	var duration: float = 0.18
	var total: int = int(SAMPLE_RATE * duration)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(total)
	var phase: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 303
	for i: int in range(total):
		var t: float = float(i) / float(total)
		var env: float = exp(-t * 5.5)
		var freq: float = lerpf(580.0, 110.0, t * t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var tone: float = sin(phase) * 0.6 + sin(phase * 2.0) * 0.2
		var spark: float = rng.randf_range(-1.0, 1.0) * exp(-t * 14.0) * 0.35
		samples[i] = (tone + spark) * env * 0.5
	return _create_wav_from_samples(samples)


func _make_player_hit() -> AudioStreamWAV:
	var duration: float = 0.16
	var total: int = int(SAMPLE_RATE * duration)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(total)
	var phase: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 404
	for i: int in range(total):
		var t: float = float(i) / float(total)
		var env: float = exp(-t * 6.5)
		var freq: float = lerpf(190.0, 68.0, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var buzz: float = clampf(sin(phase) * 1.6, -1.0, 1.0)
		var grit: float = rng.randf_range(-1.0, 1.0) * exp(-t * 12.0) * 0.3
		samples[i] = (buzz * 0.65 + grit) * env * 0.58
	return _create_wav_from_samples(samples)


func _make_enemy_shoot() -> AudioStreamWAV:
	var duration: float = 0.11
	var total: int = int(SAMPLE_RATE * duration)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(total)
	var phase: float = 0.0
	for i: int in range(total):
		var t: float = float(i) / float(total)
		var env: float = minf(t * 25.0, 1.0) * exp(-t * 11.0)
		var freq: float = lerpf(940.0, 280.0, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		samples[i] = (sin(phase) * 0.72 + sin(phase * 1.5) * 0.28) * env * 0.42
	return _create_wav_from_samples(samples)


func _make_neo_telegraph() -> AudioStreamWAV:
	var duration: float = 0.28
	var total: int = int(SAMPLE_RATE * duration)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(total)
	var phase: float = 0.0
	for i: int in range(total):
		var t: float = float(i) / float(total)
		var env: float = sin(t * PI)
		var freq: float = lerpf(320.0, 740.0, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		samples[i] = sin(phase) * env * 0.40
	return _create_wav_from_samples(samples)


func _make_neo_dash() -> AudioStreamWAV:
	var duration: float = 0.16
	var total: int = int(SAMPLE_RATE * duration)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(total)
	var phase: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 505
	for i: int in range(total):
		var t: float = float(i) / float(total)
		var env: float = exp(-t * 7.0)
		var freq: float = lerpf(540.0, 120.0, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var whoosh: float = rng.randf_range(-1.0, 1.0) * 0.45
		samples[i] = (sin(phase) * 0.55 + whoosh) * env * 0.50
	return _create_wav_from_samples(samples)


func _make_xp_pickup() -> AudioStreamWAV:
	var duration: float = 0.09
	var total: int = int(SAMPLE_RATE * duration)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(total)
	var phase: float = 0.0
	for i: int in range(total):
		var t: float = float(i) / float(total)
		var attack: float = minf(t * 20.0, 1.0)
		var env: float = attack * exp(-t * 7.5)
		var freq: float = lerpf(880.0, 1174.66, t * 0.5)
		phase += TAU * freq / float(SAMPLE_RATE)
		samples[i] = (sin(phase) * 0.78 + sin(phase * 2.0) * 0.22) * env * 0.34
	return _create_wav_from_samples(samples)


func _make_perm_upgrade() -> AudioStreamWAV:
	var duration: float = 0.72
	var total: int = int(SAMPLE_RATE * duration)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(total)
	var freqs: Array[float] = [261.63, 392.0, 523.25, 659.25, 783.99, 1046.5]
	for i: int in range(total):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var norm: float = sec / duration
		var val: float = 0.0
		for n_idx: int in range(freqs.size()):
			var onset: float = float(n_idx) * 0.055
			if sec >= onset:
				var dt: float = sec - onset
				var env: float = minf(dt * 30.0, 1.0) * exp(-dt * 3.2)
				var f: float = freqs[n_idx]
				val += (sin(TAU * f * dt) * 0.75 + sin(TAU * f * 2.0 * dt) * 0.25) * env
		var fade_out: float = 1.0 - maxf(0.0, (norm - 0.82) / 0.18)
		samples[i] = val * 0.16 * fade_out
	return _create_wav_from_samples(samples)


func _make_boss_warning() -> AudioStreamWAV:
	# Mega Man X-style urgent 4-pulse klaxon siren (2.4s)
	var duration: float = 2.4
	var total: int = int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var phase: float = 0.0
	var cycle_dur: float = 0.60
	for i: int in range(total):
		var t: float = float(i) / float(SAMPLE_RATE)
		var local_t: float = fmod(t, cycle_dur)
		var p: float = local_t / cycle_dur
		# Active siren burst for first 75% of each 0.6s cycle, crisp gap for last 25%
		if p >= 0.78:
			samples[i] = 0.0
			continue
		var burst_p: float = p / 0.78
		var freq: float = lerpf(920.0, 460.0, burst_p)
		phase += TAU * freq / float(SAMPLE_RATE)
		var sq: float = 1.0 if sin(phase) >= 0.0 else -1.0
		var tri: float = sin(phase) * 0.55 + sq * 0.28 + sin(phase * 0.5) * 0.17
		var env: float = minf(1.0, burst_p * 10.0) * (1.0 - maxf(0.0, (burst_p - 0.85) / 0.15))
		samples[i] = tri * env * 0.36
	return _create_wav_from_samples(samples)


func _make_beacon_alert() -> AudioStreamWAV:
	var duration: float = 0.36
	var total: int = int(SAMPLE_RATE * duration)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(total)
	for i: int in range(total):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var val: float = 0.0
		if sec < 0.15:
			var t1: float = sec / 0.15
			val = sin(TAU * 784.0 * sec) * sin(t1 * PI) * 0.42
		elif sec >= 0.18 and sec < 0.35:
			var dt: float = sec - 0.18
			var t2: float = dt / 0.17
			val = sin(TAU * 1046.5 * dt) * sin(t2 * PI) * 0.46
		samples[i] = val
	return _create_wav_from_samples(samples)


func _make_ui_click() -> AudioStreamWAV:
	var duration: float = 0.045
	var total: int = int(SAMPLE_RATE * duration)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(total)
	var phase: float = 0.0
	for i: int in range(total):
		var t: float = float(i) / float(total)
		var env: float = exp(-t * 14.0)
		var freq: float = lerpf(980.0, 520.0, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		samples[i] = sin(phase) * env * 0.38
	return _create_wav_from_samples(samples)


func _make_ui_hover() -> AudioStreamWAV:
	var duration: float = 0.028
	var total: int = int(SAMPLE_RATE * duration)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(total)
	for i: int in range(total):
		var t: float = float(i) / float(total)
		var env: float = sin(t * PI) * exp(-t * 6.0)
		samples[i] = sin(TAU * 1120.0 * (float(i) / float(SAMPLE_RATE))) * env * 0.22
	return _create_wav_from_samples(samples)


func _make_arpeggio(notes: Array[float], step_sec: float, tail_sec: float, gain: float) -> AudioStreamWAV:
	var duration: float = float(notes.size() - 1) * step_sec + tail_sec
	var total: int = int(SAMPLE_RATE * duration)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(total)
	for i: int in range(total):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var val: float = 0.0
		for n_idx: int in range(notes.size()):
			var onset: float = float(n_idx) * step_sec
			if sec >= onset:
				var dt: float = sec - onset
				var env: float = minf(dt * 45.0, 1.0) * exp(-dt * 6.0)
				var f: float = notes[n_idx]
				val += (sin(TAU * f * dt) * 0.8 + sin(TAU * f * 2.0 * dt) * 0.2) * env
		samples[i] = val * gain * 0.55
	return _create_wav_from_samples(samples)


func _make_s_pen_fire() -> AudioStreamWAV:
	var duration: float = 0.12
	var total: int = int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var phase: float = 0.0
	for i: int in range(total):
		var t: float = float(i) / float(SAMPLE_RATE)
		var prog: float = t / duration
		var freq: float = lerpf(1560.0, 520.0, prog * prog)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = minf(1.0, t * 80.0) * exp(-t * 14.0)
		samples[i] = (sin(phase) * 0.65 + sin(phase * 1.5) * 0.35) * env * 0.45
	return _create_wav_from_samples(samples)


func _make_drone_fire() -> AudioStreamWAV:
	var duration: float = 0.085
	var total: int = int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var phase: float = 0.0
	for i: int in range(total):
		var t: float = float(i) / float(SAMPLE_RATE)
		var prog: float = t / duration
		var freq: float = lerpf(1180.0, 740.0, prog)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = minf(1.0, t * 90.0) * exp(-t * 20.0)
		samples[i] = (sin(phase) * 0.7 + sin(phase * 2.0) * 0.3) * env * 0.36
	return _create_wav_from_samples(samples)


func _make_parry_deflect() -> AudioStreamWAV:
	var duration: float = 0.24
	var total: int = int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var p1: float = 0.0
	var p2: float = 0.0
	for i: int in range(total):
		var t: float = float(i) / float(SAMPLE_RATE)
		p1 += TAU * 880.0 / float(SAMPLE_RATE)
		p2 += TAU * 1320.0 / float(SAMPLE_RATE)
		var clang: float = (sin(p1) * 0.55 + sin(p2) * 0.45) * exp(-t * 11.0)
		var sparkle: float = sin(TAU * 2110.0 * t) * exp(-t * 18.0) * 0.35
		samples[i] = clampf((clang + sparkle) * 0.58, -0.95, 0.95)
	return _create_wav_from_samples(samples)


func _make_chip_restore() -> AudioStreamWAV:
	return _make_arpeggio([440.0, 554.37, 659.25, 880.0, 1108.73, 1318.51], 0.065, 0.45, 0.44)
