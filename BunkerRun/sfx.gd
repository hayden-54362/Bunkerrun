extends RefCounted

# Every sound is generated in code, so the game needs no audio files

const RATE = 22050
static var _cache = {}


static func stream(name):
	if _cache.has(name):
		return _cache[name]
	var length = {"shot": 0.22, "quiet": 0.1, "click": 0.05, "clank": 0.25, "door": 1.2,
		"hum": 1.0, "radio": 4.0, "meow": 0.45, "ding": 0.4}[name]
	var count = int(length * RATE)
	var data = PackedByteArray()
	data.resize(count * 2)
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(name)
	var low = 0.0
	for i in count:
		var t = float(i) / RATE
		var left = 1.0 - float(i) / count
		var noise = rng.randf_range(-1.0, 1.0)
		low = lerp(low, noise, 0.08)
		var v = 0.0
		match name:
			"shot": v = (noise * 0.6 + low * 1.8) * pow(left, 3.0)
			"quiet": v = low * 1.2 * pow(left, 2.0)
			"click": v = noise * 0.5 * left
			"clank": v = (sin(TAU * 420.0 * t) + sin(TAU * 1130.0 * t) * 0.6 + noise * 0.2) * 0.35 * pow(left, 3.0)
			"door": v = (low * 1.6 + sin(TAU * 55.0 * t) * 0.3) * min(1.0, min(t * 8.0, left * 5.0))
			"hum": v = sin(TAU * 50.0 * t) * 0.3 + sin(TAU * 100.0 * t) * 0.15 + low * 0.2
			"radio":
				var notes = [220.0, 262.0, 330.0, 294.0, 262.0, 330.0, 392.0, 330.0]
				var beat = fmod(t, 0.5) / 0.5
				v = sin(TAU * notes[int(t * 2.0) % 8] * t) * 0.3 * (1.0 - beat) + noise * 0.03
			"meow": v = sin(TAU * (520.0 * t + 500.0 * t * t - 800.0 * t * t * t)) * 0.4 * sin(PI * (1.0 - left))
			"ding": v = sin(TAU * 1320.0 * t) * 0.4 * pow(left, 2.0)
		data.encode_s16(i * 2, int(clamp(v, -1.0, 1.0) * 32000.0))
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	if name in ["hum", "radio"]:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = count
	_cache[name] = wav
	return wav


static func speaker(parent, pos, name, volume = 0.0, reach = 18.0):
	var p = AudioStreamPlayer3D.new()
	p.stream = stream(name)
	p.position = pos
	p.volume_db = volume
	p.max_distance = reach
	parent.add_child(p)
	return p


static func play(parent, pos, name, volume = 0.0):
	# One-off sound at a world position that cleans itself up
	var p = speaker(parent, Vector3.ZERO, name, volume, 60.0)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()
