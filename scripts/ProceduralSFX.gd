class_name ProceduralSFX
extends Node

const SAMPLE_RATE := 22050
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _cursor := 0
var _cooldowns: Dictionary = {}


func _ready() -> void:
	for i in range(16):
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_players.append(p)

	_streams["build"] = _synth_sweep(0.15, 190.0, 390.0, 0.35, false)
	_streams["launchpad"] = _synth_sweep(0.22, 120.0, 720.0, 0.45, false)
	_streams["splat"] = _synth_noise(0.10, 0.32, 900.0)
	_streams["grind"] = _synth_noise(0.11, 0.28, 520.0)
	_streams["gatling"] = _synth_sweep(0.055, 310.0, 75.0, 0.22, true)
	_streams["tesla"] = _synth_sweep(0.24, 1550.0, 95.0, 0.36, true)
	_streams["boom"] = _synth_boom(0.55, 1.0)
	_streams["nuke"] = _synth_boom(1.8, 1.5)
	_streams["jet"] = _synth_noise(0.85, 0.40, 1400.0)
	_streams["laser"] = _synth_sweep(0.11, 260.0, 105.0, 0.24, true)
	_streams["swords"] = _synth_sweep(0.32, 820.0, 1420.0, 0.28, false)
	_streams["roar"] = _synth_sweep(0.85, 135.0, 36.0, 0.48, true)


func play(sfx_name: String, vol_db: float = -6.0, min_gap: float = 0.04) -> void:
	if not _streams.has(sfx_name):
		return
	var now := Time.get_ticks_msec() * 0.001
	if _cooldowns.has(sfx_name) and now - float(_cooldowns[sfx_name]) < min_gap:
		return
	_cooldowns[sfx_name] = now

	var p := _players[_cursor]
	_cursor = (_cursor + 1) % _players.size()
	p.stream = _streams[sfx_name]
	p.volume_db = vol_db
	p.pitch_scale = randf_range(0.92, 1.09)
	p.play()


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _synth_sweep(dur: float, f0: float, f1: float, amp: float, saw: bool) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var freq := lerpf(f0, f1, t)
		ph += freq * TAU / SAMPLE_RATE
		var wave := (fmod(ph / TAU, 1.0) * 2.0 - 1.0) if saw else sin(ph)
		var env := pow(1.0 - t, 1.8)
		buf[i] = wave * env * amp
	return _make_wav(buf)


func _synth_noise(dur: float, amp: float, cutoff: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var alpha := clampf(cutoff / float(SAMPLE_RATE) * 4.0, 0.02, 0.9)
	for i in range(n):
		var t := float(i) / float(n)
		var r := randf_range(-1.0, 1.0)
		lp = lerpf(lp, r, alpha)
		buf[i] = lp * pow(1.0 - t, 1.5) * amp
	return _make_wav(buf)


func _synth_boom(dur: float, power: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var freq := lerpf(92.0, 18.0, pow(t, 0.6))
		ph += freq * TAU / SAMPLE_RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), lerpf(0.28, 0.03, t))
		var env := pow(1.0 - t, 1.45)
		buf[i] = clampf((sin(ph) * 0.65 + lp * 0.85) * env * 0.65 * power, -1.0, 1.0)
	return _make_wav(buf)
