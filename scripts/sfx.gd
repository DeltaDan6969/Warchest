extends Node
## Every sound is made here in code, so there are no sound files to license.

const RATE := 22050
var _sounds := {}
var _players: Array[AudioStreamPlayer3D] = []
var _next := 0

func _ready() -> void:
	seed(7)
	_sounds = {
		"pistol": _shot(0.38, 16.0, 0.42, 130.0),
		"heavy": _shot(0.6, 10.0, 0.6, 75.0),
		"rifle": _shot(0.5, 12.0, 0.55, 95.0),
		"suppressed": _shot(0.2, 30.0, 0.16, 190.0, 0.45),
		"click": _tick(0.03, 2400.0, 0.4),
		"mag_out": _tick(0.09, 700.0, 0.5),
		"mag_in": _double_tick(520.0, 900.0, 0.7),
		"slide": _double_tick(1300.0, 800.0, 0.7),
		"attach": _double_tick(1800.0, 1100.0, 0.5),
		"steel": _ring([1240.0, 2113.0, 3390.0, 4720.0], 0.9, 6.0),
		"paper": _tick(0.05, 340.0, 0.5),
		"cash": _notes([1318.5, 1760.0], 0.09),
		"no": _notes([220.0, 174.6], 0.13),
		"go": _notes([880.0], 0.35),
		"enemy": _shot(0.42, 13.0, 0.35, 110.0, 0.9),
		"glass": _smash(),
		"door": _creak(),
		"whizz": _whizz(),
		"thud": _tick(0.09, 150.0, 0.8),
		"hurt": _tick(0.22, 90.0, 0.95),
		"wave": _notes([392.0, 523.3, 659.3], 0.16),
		"end": _notes([880.0, 659.3, 440.0], 0.18),
	}
	randomize()
	for i in 24:
		var player := AudioStreamPlayer3D.new()
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		player.unit_size = 6.0
		player.max_polyphony = 1
		add_child(player)
		_players.append(player)

func play(sound: String, at: Vector3, volume_db := 0.0) -> void:
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = _sounds[sound]
	player.global_position = at
	player.volume_db = volume_db
	player.pitch_scale = randf_range(0.96, 1.04)
	player.play()

func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	return wav

func _buffer(seconds: float) -> PackedFloat32Array:
	var buffer := PackedFloat32Array()
	buffer.resize(int(seconds * RATE))
	return buffer

func _shot(seconds: float, decay: float, brightness: float, thump: float, level := 0.95) -> AudioStreamWAV:
	var out := _buffer(seconds)
	var low := 0.0
	for i in out.size():
		var t := float(i) / RATE
		low = lerpf(low, randf_range(-1.0, 1.0), brightness * exp(-t * 7.0) + 0.04)
		var body := sin(TAU * thump * t * exp(-t * 6.0)) * exp(-t * 22.0)
		var fade := minf(1.0, (seconds - t) * 20.0)
		out[i] = tanh((low * 1.9 * exp(-t * decay) + body * 0.9) * 1.6) * level * fade
	return _wav(out)

func _smash() -> AudioStreamWAV:
	var out := _buffer(0.7)
	var rings := []
	for i in 14:
		rings.append([randf_range(1800.0, 6500.0), randf_range(0.0, 0.22), randf_range(14.0, 40.0)])
	for i in out.size():
		var t := float(i) / RATE
		var total := randf_range(-1.0, 1.0) * exp(-t * 45.0) * 0.6
		for ring in rings:
			if t > ring[1]:
				total += sin(TAU * ring[0] * t) * exp(-(t - ring[1]) * ring[2]) * 0.13
		out[i] = clampf(total, -1.0, 1.0)
	return _wav(out)

func _creak() -> AudioStreamWAV:
	var out := _buffer(0.55)
	var turn := 0.0
	for i in out.size():
		var t := float(i) / RATE
		turn += (95.0 + 60.0 * sin(t * 9.0) + randf_range(-25.0, 25.0)) / RATE
		out[i] = (fmod(turn, 1.0) - 0.5) * sin(PI * t / 0.55) * 0.22
	return _wav(out)

func _whizz() -> AudioStreamWAV:
	var out := _buffer(0.22)
	var low := 0.0
	for i in out.size():
		var t := float(i) / RATE
		low = lerpf(low, randf_range(-1.0, 1.0), 0.65 - t * 2.2)
		out[i] = low * sin(PI * t / 0.22) * 0.7
	return _wav(out)

func _tick(seconds: float, pitch: float, level: float) -> AudioStreamWAV:
	var out := _buffer(seconds)
	for i in out.size():
		var t := float(i) / RATE
		out[i] = (sin(TAU * pitch * t) * 0.6 + randf_range(-0.5, 0.5)) * exp(-t * 5.0 / seconds) * level
	return _wav(out)

func _double_tick(first: float, second: float, level: float) -> AudioStreamWAV:
	var out := _buffer(0.16)
	for i in out.size():
		var t := float(i) / RATE
		var late := t - 0.075
		out[i] = (sin(TAU * first * t) * 0.5 + randf_range(-0.5, 0.5)) * exp(-t * 90.0) * level
		if late > 0.0:
			out[i] += (sin(TAU * second * late) * 0.6 + randf_range(-0.5, 0.5)) * exp(-late * 70.0) * level
	return _wav(out)

func _ring(tones: Array, seconds: float, decay: float) -> AudioStreamWAV:
	var out := _buffer(seconds)
	for i in out.size():
		var t := float(i) / RATE
		for k in tones.size():
			out[i] += sin(TAU * tones[k] * t) * exp(-t * decay * (1.0 + k * 0.6)) * 0.28
	return _wav(out)

func _notes(tones: Array, each: float) -> AudioStreamWAV:
	var out := _buffer(each * tones.size() + 0.12)
	for i in out.size():
		var t := float(i) / RATE
		var k := mini(int(t / each), tones.size() - 1)
		var since := t - k * each
		var fade := minf(1.0, (float(out.size() - i) / RATE) * 15.0)
		out[i] = sin(TAU * tones[k] * t) * exp(-since * 9.0) * minf(1.0, since * 300.0) * 0.4 * fade
	return _wav(out)
