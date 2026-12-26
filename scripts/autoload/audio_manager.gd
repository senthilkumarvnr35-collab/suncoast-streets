extends Node

## Lightweight procedural AudioStreamWAV synthesizer so the game has crisp SFX
## with zero external audio files or broken imports.

const SAMPLE_RATE: int = 22050

var _sounds: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _engine_player: AudioStreamPlayer
var _siren_player: AudioStreamPlayer
var _siren_phase: float = 0.0
var _engine_active: bool = false
var _siren_active: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_sfx_pool()
	_synthesize_all_sounds()
	_setup_loops()

func _build_sfx_pool() -> void:
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_players.append(p)

func _setup_loops() -> void:
	_engine_player = AudioStreamPlayer.new()
	_engine_player.stream = _make_engine_loop()
	_engine_player.volume_db = -20.0
	add_child(_engine_player)

	_siren_player = AudioStreamPlayer.new()
	_siren_player.stream = _make_siren_loop()
	_siren_player.volume_db = -22.0
	add_child(_siren_player)

func _synthesize_all_sounds() -> void:
	_sounds["click"] = _make_tone(640.0, 880.0, 0.06, 0.18, "sine")
	_sounds["jump"] = _make_tone(210.0, 480.0, 0.14, 0.22, "triangle")
	_sounds["punch"] = _make_noise_burst(0.11, 0.45, 0.35)
	_sounds["shot"] = _make_gunshot()
	_sounds["crash"] = _make_noise_burst(0.28, 0.65, 0.65)
	_sounds["horn"] = _make_chord([392.0, 494.0], 0.24, 0.22)
	_sounds["cash"] = _make_arpeggio([659.0, 880.0, 1175.0], 0.08, 0.26)
	_sounds["heal"] = _make_arpeggio([523.0, 659.0, 784.0], 0.09, 0.24)
	_sounds["mission_ok"] = _make_arpeggio([523.0, 659.0, 784.0, 1047.0], 0.11, 0.30)
	_sounds["door"] = _make_tone(180.0, 95.0, 0.12, 0.28, "triangle")
	_sounds["wasted"] = _make_tone(240.0, 68.0, 0.75, 0.34, "saw")
	_sounds["stunt"] = _make_arpeggio([440.0, 587.0, 880.0, 1318.0], 0.09, 0.30)
	_sounds["step"] = _make_noise_burst(0.04, 0.11, 0.8)

func play_sfx(sound_name: String, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if not GameState.audio_enabled:
		return
	if not _sounds.has(sound_name):
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = _sounds[sound_name]
			p.volume_db = volume_db
			p.pitch_scale = pitch_scale
			p.play()
			return
	# Fallback: reuse slot 0
	var fallback := _sfx_players[0]
	fallback.stream = _sounds[sound_name]
	fallback.volume_db = volume_db
	fallback.pitch_scale = pitch_scale
	fallback.play()

func update_engine(active: bool, speed_ratio: float, nitro_on: bool) -> void:
	if not GameState.audio_enabled or GameState.game_mode != "playing":
		if _engine_active:
			_engine_player.stop()
			_engine_active = false
		return
	if active:
		if not _engine_active:
			_engine_player.play()
			_engine_active = true
		var target_pitch: float = lerp(0.72, 2.05, clamp(speed_ratio, 0.0, 1.0))
		if nitro_on:
			target_pitch += 0.35
		_engine_player.pitch_scale = lerp(_engine_player.pitch_scale, target_pitch, 0.12)
		_engine_player.volume_db = lerp(-18.0, -9.0, clamp(speed_ratio, 0.0, 1.0))
	elif _engine_active:
		_engine_player.stop()
		_engine_active = false

func update_siren(active: bool, closest_dist: float, delta: float) -> void:
	if not GameState.audio_enabled or GameState.game_mode != "playing" or not active:
		if _siren_active:
			_siren_player.stop()
			_siren_active = false
		return
	if not _siren_active:
		_siren_player.play()
		_siren_active = true
	_siren_phase += delta * 2.3
	_siren_player.pitch_scale = 0.85 + 0.35 * sin(_siren_phase * TAU * 0.5)
	var atten: float = clamp(1.0 - closest_dist / 110.0, 0.0, 1.0)
	_siren_player.volume_db = lerp(-42.0, -14.0, atten * atten)

# --- Procedural waveform builders ---

func _bytes_to_wav(samples: PackedByteArray, loop: bool = false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = samples
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav

func _make_tone(f0: float, f1: float, duration: float, amp: float, wave: String) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / maxf(1.0, float(count - 1))
		var freq: float = lerp(f0, f1, t)
		phase += TAU * freq / SAMPLE_RATE
		var s := 0.0
		match wave:
			"sine":
				s = sin(phase)
			"triangle":
				s = 2.0 * abs(fmod(phase / TAU, 1.0) * 2.0 - 1.0) - 1.0
			"saw":
				s = fmod(phase / TAU, 1.0) * 2.0 - 1.0
		var env: float = (1.0 - t) * min(1.0, t * 25.0)
		var v := int(clamp(s * env * amp * 127.0, -127.0, 127.0))
		buf[i] = (v & 0xFF)
	return _bytes_to_wav(buf)

func _make_noise_burst(duration: float, amp: float, decay_pow: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(count)
	var lp := 0.0
	for i in count:
		var t := float(i) / maxf(1.0, float(count - 1))
		var raw := randf_range(-1.0, 1.0)
		lp = lerp(lp, raw, 0.35)
		var env := pow(1.0 - t, decay_pow)
		var v := int(clamp(lp * env * amp * 127.0, -127.0, 127.0))
		buf[i] = (v & 0xFF)
	return _bytes_to_wav(buf)

func _make_gunshot() -> AudioStreamWAV:
	var count := int(0.16 * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / maxf(1.0, float(count - 1))
		phase += TAU * lerp(360.0, 55.0, t) / SAMPLE_RATE
		var body := sin(phase) * pow(1.0 - t, 1.8)
		var crack := randf_range(-1.0, 1.0) * pow(1.0 - t, 3.2)
		var v := int(clamp((body * 0.5 + crack * 0.65) * 0.65 * 127.0, -127.0, 127.0))
		buf[i] = (v & 0xFF)
	return _bytes_to_wav(buf)

func _make_chord(freqs: Array, duration: float, amp: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(count)
	for i in count:
		var t := float(i) / maxf(1.0, float(count - 1))
		var s := 0.0
		for f in freqs:
			s += sin(TAU * float(f) * float(i) / SAMPLE_RATE)
		s /= max(1.0, float(freqs.size()))
		var env: float = minf(1.0, t * 20.0) * minf(1.0, (1.0 - t) * 10.0)
		var v := int(clamp(s * env * amp * 127.0, -127.0, 127.0))
		buf[i] = (v & 0xFF)
	return _bytes_to_wav(buf)

func _make_arpeggio(freqs: Array, note_len: float, amp: float) -> AudioStreamWAV:
	var per_note := int(note_len * SAMPLE_RATE)
	var total := per_note * freqs.size()
	var buf := PackedByteArray()
	buf.resize(total)
	for idx in freqs.size():
		var f := float(freqs[idx])
		for i in per_note:
			var t: float = float(i) / maxf(1.0, float(per_note - 1))
			var s := sin(TAU * f * float(i) / SAMPLE_RATE) + 0.25 * sin(TAU * f * 2.0 * float(i) / SAMPLE_RATE)
			var env: float = minf(1.0, t * 24.0) * pow(1.0 - t, 0.8)
			var v := int(clamp(s * 0.8 * env * amp * 127.0, -127.0, 127.0))
			buf[idx * per_note + i] = (v & 0xFF)
	return _bytes_to_wav(buf)

func _make_engine_loop() -> AudioStreamWAV:
	# Smooth warm low engine harmonic cycle (exact integer cycles for seamless loop)
	var count := 2205 # 0.1s at 22050Hz
	var buf := PackedByteArray()
	buf.resize(count)
	for i in count:
		var u := float(i) / float(count)
		var s := sin(TAU * 6.0 * u) * 0.52 + sin(TAU * 12.0 * u) * 0.28 + sin(TAU * 18.0 * u) * 0.15
		var v := int(clamp(s * 0.55 * 127.0, -127.0, 127.0))
		buf[i] = (v & 0xFF)
	return _bytes_to_wav(buf, true)

func _make_siren_loop() -> AudioStreamWAV:
	var count := 2205
	var buf := PackedByteArray()
	buf.resize(count)
	for i in count:
		var u := float(i) / float(count)
		var s := sin(TAU * 72.0 * u) * 0.6 + sin(TAU * 144.0 * u) * 0.18
		var v := int(clamp(s * 0.48 * 127.0, -127.0, 127.0))
		buf[i] = (v & 0xFF)
	return _bytes_to_wav(buf, true)
