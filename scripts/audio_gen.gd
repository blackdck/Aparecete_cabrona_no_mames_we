class_name AudioGen
## Genera AudioStreamWAV por codigo (sin assets binarios).

const SAMPLE_RATE := 22050


static func wav_from_samples(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


static func drone(duration := 6.0) -> AudioStreamWAV:
	var n := int(duration * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		p1 += TAU * 55.0 / SAMPLE_RATE
		p2 += TAU * 55.7 / SAMPLE_RATE
		var v := (sin(p1) + sin(p2)) * 0.18
		v += sin(TAU * 110.3 * t) * 0.05
		v += sin(TAU * 0.9 * t) * 0.03
		var lfo := 0.55 + 0.45 * sin(TAU * 0.13 * t)
		s[i] = v * lfo
	return wav_from_samples(s, true)


static func whispers(duration := 8.0) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var n := int(duration * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var prev := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var white := rng.randf_range(-1.0, 1.0)
		prev = prev * 0.97 + white * 0.03
		var gate := maxf(0.0, sin(TAU * 0.42 * t + sin(TAU * 0.11 * t) * 2.0))
		gate = pow(gate, 1.6)
		s[i] = prev * 2.6 * gate
	return wav_from_samples(s, true)


static func heartbeat() -> AudioStreamWAV:
	var duration := 1.0
	var n := int(duration * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var v := 0.0
		if t < 0.15:
			v += sin(TAU * 58.0 * t) * (1.0 - t / 0.15)
		var b2 := t - 0.28
		if b2 >= 0.0 and b2 < 0.15:
			v += 0.7 * sin(TAU * 50.0 * b2) * (1.0 - b2 / 0.15)
		s[i] = v * 0.85
	return wav_from_samples(s, true)


static func footstep() -> AudioStreamWAV:
	var duration := 0.16
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var n := int(duration * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var prev := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var white := rng.randf_range(-1.0, 1.0)
		prev = prev * 0.88 + white * 0.12
		var env := exp(-t * 32.0)
		s[i] = prev * env * 1.6
	return wav_from_samples(s, false)


static func sting() -> AudioStreamWAV:
	var duration := 1.2
	var n := int(duration * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var env := exp(-t * 4.0)
		var v := 0.0
		v += sin(TAU * 180.0 * t) * 0.4
		v += sin(TAU * 233.0 * t) * 0.3
		v += sin(TAU * 93.0 * t) * 0.5
		var tremble := 1.0 + 0.3 * sin(TAU * 21.0 * t)
		s[i] = v * env * tremble * 0.8
	return wav_from_samples(s, false)
