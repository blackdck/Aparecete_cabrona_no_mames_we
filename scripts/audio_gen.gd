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


static func screech() -> AudioStreamWAV:
	var duration := 1.7
	var n := int(duration * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var p1 := 0.0
	var p2 := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var sweep := 620.0 * exp(-t * 1.6) + 210.0
		sweep *= 1.0 + 0.05 * sin(TAU * 11.0 * t)
		p1 += TAU * sweep / SAMPLE_RATE
		p2 += TAU * sweep * 1.53 / SAMPLE_RATE
		var saw := fposmod(p1 / TAU, 1.0) * 2.0 - 1.0
		var v := sin(p1) * 0.45 + saw * 0.35 + sin(p2) * 0.2
		v += rng.randf_range(-1.0, 1.0) * 0.12
		var env: float = minf(t / 0.03, 1.0) * exp(-t * 2.1)
		s[i] = v * env * 0.85
	return wav_from_samples(s, false)


static func creak() -> AudioStreamWAV:
	var duration := 2.8
	var n := int(duration * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	var phase := 0.0
	var freq := 110.0
	var amp := 0.0
	var next_event := 0.1
	var event_end := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		if t >= next_event:
			freq = rng.randf_range(70.0, 170.0)
			amp = rng.randf_range(0.5, 1.0)
			event_end = t + rng.randf_range(0.15, 0.5)
			next_event = event_end + rng.randf_range(0.1, 0.6)
		if t < event_end:
			freq += rng.randf_range(-8.0, 10.0)
			freq = clampf(freq, 55.0, 220.0)
			phase += TAU * freq / SAMPLE_RATE
			var saw := fposmod(phase / TAU, 1.0) * 2.0 - 1.0
			var jitter := 0.75 + 0.25 * sin(phase * 3.7)
			s[i] = (saw * 0.6 + sin(phase) * 0.4) * amp * jitter * 0.8
	return wav_from_samples(s, false)


static func knock() -> AudioStreamWAV:
	var duration := 2.2
	var n := int(duration * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 83
	var times: Array = []
	var t0 := 0.05
	for i in 3:
		times.append(t0)
		t0 += rng.randf_range(0.35, 0.8)
	for tk in times:
		var start := int(float(tk) * SAMPLE_RATE)
		var kn := int(0.25 * SAMPLE_RATE)
		var kf := rng.randf_range(56.0, 75.0)
		for j in kn:
			var idx := start + j
			if idx >= n:
				break
			var t := float(j) / SAMPLE_RATE
			var thump := sin(TAU * kf * t) * exp(-t * 22.0)
			var click := rng.randf_range(-1.0, 1.0) * exp(-t * 90.0) * 0.5
			s[idx] = clampf(s[idx] + thump * 0.9 + click, -1.0, 1.0)
	return wav_from_samples(s, false)


static func breath() -> AudioStreamWAV:
	var duration := 4.0
	var n := int(duration * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 97
	var prev := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var cycle := fposmod(t, 2.4) / 2.4
		var gate: float = pow(sin(PI * cycle), 1.5)
		if cycle > 0.5:
			gate *= 0.55
		var white := rng.randf_range(-1.0, 1.0)
		prev = prev * 0.92 + white * 0.08
		var growl := sin(TAU * 52.0 * t) * 0.18
		s[i] = (prev * 2.2 + growl) * gate * 0.8
	return wav_from_samples(s, true)


static func beacon() -> AudioStreamWAV:
	var duration := 2.4
	var n := int(duration * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var v := 0.0
		for pulse in [0.0, 1.2]:
			var tp: float = t - float(pulse)
			if tp >= 0.0:
				var env := exp(-tp * 3.2)
				v += (sin(TAU * 196.0 * tp) * 0.5 + sin(TAU * 392.0 * tp) * 0.25 + sin(TAU * 587.0 * tp) * 0.1) * env
		s[i] = v * 0.5
	return wav_from_samples(s, true)


static func hiss() -> AudioStreamWAV:
	var duration := 0.9
	var n := int(duration * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 113
	var prev := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var white := rng.randf_range(-1.0, 1.0)
		prev = prev * 0.85 + white * 0.15
		var sweep := 260.0 * exp(-t * 3.0) + 60.0
		var v := prev * 2.4 * 0.5 + sin(TAU * sweep * t) * 0.2
		var env: float = minf(t / 0.02, 1.0) * exp(-t * 4.5)
		s[i] = v * env * 0.7
	return wav_from_samples(s, false)


static func key_chime() -> AudioStreamWAV:
	var duration := 1.1
	var n := int(duration * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var v := 0.0
		v += sin(TAU * 1568.0 * t) * exp(-t * 5.0) * 0.45
		v += sin(TAU * 2093.0 * t) * exp(-t * 7.0) * 0.22
		var t2 := t - 0.38
		if t2 > 0.0:
			v += sin(TAU * 1245.0 * t2) * exp(-t2 * 5.0) * 0.4
			v += sin(TAU * 1865.0 * t2) * exp(-t2 * 7.0) * 0.18
		s[i] = v * 0.7
	return wav_from_samples(s, false)


static func radio_static() -> AudioStreamWAV:
	var duration := 3.0
	var n := int(duration * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var prev := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var white := rng.randf_range(-1.0, 1.0)
		prev = prev * 0.72 + white * 0.28
		var tone := sin(TAU * (440.0 + 30.0 * sin(TAU * 0.13 * t)) * t) * 0.06
		var crackle := 0.0
		if rng.randf() < 0.004:
			crackle = rng.randf_range(-0.6, 0.6)
		var whisperish := sin(TAU * (180.0 + 60.0 * sin(TAU * 0.7 * t)) * t) * prev * 0.6
		s[i] = (prev * 0.45 + tone + crackle * 0.5 + whisperish) * 0.5
	return wav_from_samples(s, true)
