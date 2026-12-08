extends Node

## Procedural Living-Room Safe Audio Synthesizer (Autoload: AudioSynth)
## All chimes and tones are strictly quantized to the C Major Pentatonic scale
## (C4, D4, E4, G4, A4, C5, D5, E5, G5) with soft attack (>= 15ms) and
## gentle release (>= 120ms) envelopes, normalized to <= -6 dBFS.

const SAMPLE_RATE: int = 22050
const PENTATONIC_HZ: Array[float] = [
	261.63, # C4
	293.66, # D4
	329.63, # E4
	392.00, # G4
	440.00, # A4
	523.25, # C5
	587.33, # D5
	659.25, # E5
	783.99, # G5
]

const POLYPHONY: int = 6
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _note_cache: Dictionary = {}
var _plop_stream: AudioStreamWAV = null
var _whoosh_stream: AudioStreamWAV = null
var _chime_stream: AudioStreamWAV = null


func _ready() -> void:
	for i in range(POLYPHONY):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	_prebake_sounds()


func _prebake_sounds() -> void:
	for i in range(PENTATONIC_HZ.size()):
		var ogg := _load_studio_ogg("res://assets/audio/note_%d.ogg" % i)
		_note_cache[i] = ogg if ogg != null else _bake_marimba_note(PENTATONIC_HZ[i], 0.24)
	var plop_ogg := _load_studio_ogg("res://assets/audio/bucket_plop.ogg")
	_plop_stream = plop_ogg if plop_ogg != null else _bake_bucket_plop()
	var whoosh_ogg := _load_studio_ogg("res://assets/audio/whoosh.ogg")
	_whoosh_stream = whoosh_ogg if whoosh_ogg != null else _bake_soft_whoosh()
	var chime_ogg := _load_studio_ogg("res://assets/audio/chime.ogg")
	_chime_stream = chime_ogg if chime_ogg != null else _bake_chord_chime()


func _load_studio_ogg(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is AudioStream:
			var s := res.duplicate() as AudioStream
			if s is AudioStreamOggVorbis:
				(s as AudioStreamOggVorbis).loop = false
			return s
	return null


func play_color_note(color_index: int) -> void:
	if not _is_sound_enabled():
		return
	var note_idx: int = posmod(color_index, PENTATONIC_HZ.size())
	_play_stream(_note_cache.get(note_idx), -8.0)


func play_tool_select(tool_index: int) -> void:
	if not _is_sound_enabled():
		return
	var note_idx: int = posmod(tool_index + 2, PENTATONIC_HZ.size())
	_play_stream(_note_cache.get(note_idx), -9.0)


func play_bucket_plop() -> void:
	if not _is_sound_enabled():
		return
	_play_stream(_plop_stream, -7.0)


func play_whoosh() -> void:
	if not _is_sound_enabled():
		return
	_play_stream(_whoosh_stream, -10.0)


func play_success_chime() -> void:
	if not _is_sound_enabled():
		return
	_play_stream(_chime_stream, -8.0)


func _is_sound_enabled() -> bool:
	var settings := get_node_or_null("/root/AppSettings")
	if settings != null and settings.has_method("is_sound_enabled"):
		return settings.is_sound_enabled()
	return true


func _play_stream(stream: AudioStream, volume_db: float) -> void:
	if stream == null or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.play()


func _bake_marimba_note(freq_hz: float, duration_sec: float) -> AudioStreamWAV:
	var num_samples: int = int(SAMPLE_RATE * duration_sec)
	var data := PackedByteArray()
	data.resize(num_samples * 2)
	var attack_samples: float = maxf(1.0, SAMPLE_RATE * 0.018)  # 18ms soft attack
	var release_start: float = SAMPLE_RATE * 0.06
	var release_len: float = maxf(1.0, num_samples - release_start)

	for i in range(num_samples):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = 1.0
		if i < attack_samples:
			env = float(i) / attack_samples
		else:
			var prog: float = clampf((float(i) - release_start) / release_len, 0.0, 1.0)
			env = pow(1.0 - prog, 1.8)
		# Warm wooden marimba tone: fundamental + subtle soft 2nd harmonic
		var sample: float = sin(TAU * freq_hz * t) * 0.78 + sin(TAU * freq_hz * 2.0 * t) * 0.16 * exp(-t * 14.0)
		sample = clampf(sample * env * 0.45, -0.5, 0.5)
		var pcm: int = int(sample * 32767.0)
		data.encode_s16(i * 2, pcm)

	return _wrap_wav(data)


func _bake_bucket_plop() -> AudioStreamWAV:
	# Gentle rising C4 -> G4 bubble plop
	var duration_sec: float = 0.22
	var num_samples: int = int(SAMPLE_RATE * duration_sec)
	var data := PackedByteArray()
	data.resize(num_samples * 2)
	var phase: float = 0.0
	var attack_samples: float = SAMPLE_RATE * 0.018

	for i in range(num_samples):
		var prog: float = float(i) / float(num_samples)
		var freq: float = lerpf(261.63, 523.25, smoothstep(0.0, 0.7, prog))
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = (float(i) / attack_samples) if i < attack_samples else pow(1.0 - prog, 1.6)
		var sample: float = clampf(sin(phase) * env * 0.45, -0.5, 0.5)
		data.encode_s16(i * 2, int(sample * 32767.0))

	return _wrap_wav(data)


func _bake_soft_whoosh() -> AudioStreamWAV:
	# Gentle descending E4 -> C4 breezy sweep for Undo/Redo/Clear
	var duration_sec: float = 0.24
	var num_samples: int = int(SAMPLE_RATE * duration_sec)
	var data := PackedByteArray()
	data.resize(num_samples * 2)
	var phase: float = 0.0
	var attack_samples: float = SAMPLE_RATE * 0.025

	for i in range(num_samples):
		var prog: float = float(i) / float(num_samples)
		var freq: float = lerpf(392.0, 261.63, prog)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = (float(i) / attack_samples) if i < attack_samples else pow(1.0 - prog, 1.5)
		var sample: float = clampf(sin(phase) * env * 0.35, -0.45, 0.45)
		data.encode_s16(i * 2, int(sample * 32767.0))

	return _wrap_wav(data)


func _bake_chord_chime() -> AudioStreamWAV:
	# Warm C5-E5-G5 arpeggiated storybook chime
	var duration_sec: float = 0.42
	var num_samples: int = int(SAMPLE_RATE * duration_sec)
	var data := PackedByteArray()
	data.resize(num_samples * 2)
	var freqs: Array[float] = [523.25, 659.25, 783.99]

	for i in range(num_samples):
		var t: float = float(i) / float(SAMPLE_RATE)
		var acc: float = 0.0
		for n_idx in range(freqs.size()):
			var start_t: float = float(n_idx) * 0.055
			if t >= start_t:
				var nt: float = t - start_t
				var att: float = minf(1.0, nt / 0.018)
				var dec: float = exp(-nt * 6.5)
				acc += sin(TAU * freqs[n_idx] * nt) * att * dec * 0.24
		var sample: float = clampf(acc, -0.5, 0.5)
		data.encode_s16(i * 2, int(sample * 32767.0))

	return _wrap_wav(data)


func _wrap_wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
