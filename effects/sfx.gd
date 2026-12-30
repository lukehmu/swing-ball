class_name Sfx
extends Node
## Synthesises every sound at startup, so the game needs no audio files.

const RATE := 22050
const IMPACT_GAP_MSEC := 30

static var _streams: Dictionary[StringName, AudioStreamWAV] = {}

var _players: Dictionary[StringName, AudioStreamPlayer] = {}
var _last_impact_msec := -1000
var _last_impact_db := -80.0


static func _build_streams() -> void:
	if not _streams.is_empty():
		return
	_streams[&"thud"] = _to_wav(_thud(0.0))
	_streams[&"crunch"] = _to_wav(_thud(0.9))
	_streams[&"clang"] = _to_wav(_bell([310.0, 517.0, 843.0, 1290.0], 0.12, 0.04, 0.35))
	_streams[&"clink"] = _to_wav(_bell([2100.0, 3170.0, 4480.0], 0.03, 0.02, 0.15))
	_streams[&"alarm"] = _to_wav(_alarm())
	_streams[&"boom"] = _to_wav(_boom())
	_streams[&"zap"] = _to_wav(_zap())
	_streams[&"charge"] = _to_wav(_charge())
	_streams[&"tick"] = _to_wav(_bell([1200.0], 0.015, 0.015, 0.08))
	_streams[&"crumble"] = _to_wav(_crumble())
	_streams[&"hurt"] = _to_wav(_hurt())
	_streams[&"launch"] = _to_wav(_launch())
	_streams[&"wave"] = _to_wav(_chime([330.0, 495.0], 0.12))
	_streams[&"pickup"] = _to_wav(_chime([523.0, 659.0, 784.0], 0.06))


## A sine dropping in pitch, a click, and optional low-passed noise for crunch.
static func _thud(crunch: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var phase := 0.0
	var low := 0.0
	for i in int(0.3 * RATE):
		var t := float(i) / RATE
		phase += TAU * lerpf(140.0, 45.0, minf(t / 0.18, 1.0)) / RATE
		var noise := randf_range(-1.0, 1.0)
		low += (noise - low) * 0.35
		var sample := sin(phase) * exp(-t / 0.06)
		sample += noise * 0.5 * exp(-t / 0.005)
		sample += low * crunch * 1.6 * exp(-t / 0.045)
		out.append(tanh(2.0 * sample) * 0.9)
	return out


static func _bell(partials: Array[float], first_decay: float, last_decay: float, length: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in int(length * RATE):
		var t := float(i) / RATE
		var sample := 0.0
		for p in partials.size():
			var decay := lerpf(first_decay, last_decay, float(p) / maxf(partials.size() - 1, 1))
			sample += sin(TAU * partials[p] * t) * exp(-t / decay)
		out.append(sample / partials.size() * 0.9)
	return out


## A deep crack followed by falling stones: noise broken into random knocks.
static func _crumble() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var phase := 0.0
	var low := 0.0
	var knock := 1.0
	for i in int(0.9 * RATE):
		var t := float(i) / RATE
		phase += TAU * lerpf(90.0, 35.0, minf(t / 0.3, 1.0)) / RATE
		if randf() < 28.0 / RATE:
			knock = randf_range(0.4, 1.0)
		knock *= exp(-1.0 / (0.025 * RATE))
		low += (randf_range(-1.0, 1.0) - low) * 0.22
		var sample := sin(phase) * exp(-t / 0.15) + low * (knock * 2.2 + 0.3) * exp(-t / 0.35)
		out.append(tanh(1.6 * sample) * 0.9)
	return out


## An old electric bell: a hammer striking metal many times a second.
static func _alarm() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in int(1.4 * RATE):
		var t := float(i) / RATE
		var strike := fmod(t, 0.07)
		var sample := 0.0
		for partial: float in [880.0, 1420.0, 2350.0, 3310.0]:
			sample += sin(TAU * partial * t) * 0.25
		var fade := 1.0 - smoothstep(0.7, 1.4, t)
		out.append(tanh(1.5 * sample * (0.35 + 0.65 * exp(-strike / 0.025))) * 0.8 * fade)
	return out


## A deep thump under a burst of noise that dulls as it fades.
static func _boom() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var phase := 0.0
	var noise := 0.0
	for i in int(0.9 * RATE):
		var t := float(i) / RATE
		phase += TAU * (38.0 + 90.0 * exp(-t / 0.07)) / RATE
		noise = lerpf(noise, randf_range(-1.0, 1.0), 0.05 + 0.5 * exp(-t / 0.08))
		out.append(tanh(sin(phase) * 1.3 * exp(-t / 0.25) + noise * 1.6 * exp(-t / 0.2)) * 0.8 * (1.0 - t / 0.9))
	return out


## A harsh mains buzz that crackles.
static func _zap() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var crackle := 1.0
	for i in int(0.4 * RATE):
		var t := float(i) / RATE
		if randf() < 90.0 / RATE:
			crackle = randf_range(0.3, 1.0)
		var buzz := signf(sin(TAU * 100.0 * t)) * 0.5 + randf_range(-0.6, 0.6)
		out.append(tanh(buzz * crackle * 1.5) * 0.6 * exp(-t / 0.13))
	return out


## A thin whine rising until the taser fires.
static func _charge() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var phase := 0.0
	var length := Enemy.TASER_AIM_TIME
	for i in int(length * RATE):
		var progress := float(i) / RATE / length
		phase += TAU * lerpf(500.0, 1700.0, progress * progress) / RATE
		out.append(sin(phase) * 0.35 * progress * minf((1.0 - progress) / 0.03, 1.0))
	return out


static func _hurt() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var phase := 0.0
	var low := 0.0
	for i in int(0.22 * RATE):
		var t := float(i) / RATE
		phase += lerpf(400.0, 120.0, t / 0.22) / RATE
		low += ((fposmod(phase, 1.0) * 2.0 - 1.0) - low) * 0.4
		out.append(low * 0.7 * (1.0 - t / 0.22))
	return out


static func _launch() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var phase := 0.0
	var low := 0.0
	for i in int(0.4 * RATE):
		var t := float(i) / RATE
		phase += TAU * lerpf(60.0, 180.0, minf(t / 0.12, 1.0)) / RATE
		low += (randf_range(-1.0, 1.0) - low) * 0.2
		var attack := minf(t / 0.01, 1.0)
		out.append(clampf(attack * (sin(phase) * 0.8 * exp(-t / 0.08) + low * 0.9 * exp(-t / 0.12)), -0.95, 0.95))
	return out


## Soft notes played one after another.
static func _chime(notes: Array[float], gap: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in int(0.7 * RATE):
		var sample := 0.0
		for n in notes.size():
			var t := float(i) / RATE - n * gap
			if t > 0.0:
				sample += sin(TAU * notes[n] * t) * exp(-t / 0.13)
		out.append(sample * 0.4)
	return out


static func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	return wav


func _ready() -> void:
	_build_streams()
	for id in _streams:
		var player := AudioStreamPlayer.new()
		player.stream = _streams[id]
		player.max_polyphony = 6
		add_child(player)
		_players[id] = player


func play(id: StringName, volume_db := 0.0, pitch := 1.0) -> void:
	var player := _players[id]
	player.volume_db = volume_db
	player.pitch_scale = pitch * randf_range(0.94, 1.06)
	player.play()


## Like play(), but drops quieter impacts that land on top of a louder one.
func play_impact(id: StringName, volume_db: float, pitch: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_impact_msec < IMPACT_GAP_MSEC and volume_db <= _last_impact_db:
		return
	_last_impact_msec = now
	_last_impact_db = volume_db
	play(id, volume_db, pitch)
