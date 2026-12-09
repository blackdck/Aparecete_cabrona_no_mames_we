class_name SkinGen
## Texturas procedurales de piel cadaverica (sin assets binarios):
## moteado enfermo, venas ramificadas, manchas de sangre seca y
## mapa de normales derivado de la misma capa de altura.


static func corpse(seed_val: int, size: int = 256) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var base := FastNoiseLite.new()
	base.seed = seed_val
	base.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	base.frequency = 0.012
	base.fractal_octaves = 4

	var mott := FastNoiseLite.new()
	mott.seed = seed_val + 13
	mott.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	mott.frequency = 0.055
	mott.fractal_octaves = 3

	var fine := FastNoiseLite.new()
	fine.seed = seed_val + 77
	fine.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fine.frequency = 0.9
	fine.fractal_octaves = 2

	var stains: Array = []
	for i in range(6):
		stains.append({
			"c": Vector2(rng.randf_range(0.0, float(size)), rng.randf_range(0.0, float(size))),
			"r": rng.randf_range(float(size) * 0.05, float(size) * 0.15),
			"s": rng.randf_range(0.45, 0.95),
		})

	var veins := PackedFloat32Array()
	veins.resize(size * size)
	_sow_veins(veins, size, rng)

	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	var height := PackedFloat32Array()
	height.resize(size * size)

	for y in range(size):
		for x in range(size):
			var b: float = (base.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var m: float = (mott.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var g: float = (fine.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var col := Color(0.68, 0.64, 0.58).lerp(Color(0.46, 0.45, 0.44), b)
			if m > 0.60:
				var t: float = clampf((m - 0.60) / 0.28, 0.0, 1.0)
				col = col.lerp(Color(0.32, 0.26, 0.24), t * 0.85)
			elif m < 0.34:
				var t2: float = clampf((0.34 - m) / 0.28, 0.0, 1.0)
				col = col.lerp(Color(0.56, 0.56, 0.44), t2 * 0.5)
			var pos := Vector2(float(x), float(y))
			for st: Dictionary in stains:
				var c: Vector2 = st["c"]
				var r: float = st["r"]
				var s: float = st["s"]
				var d: float = pos.distance_to(c) / r + (g - 0.5) * 0.5
				if d < 1.0:
					var k: float = pow(1.0 - clampf(d, 0.0, 1.0), 1.4) * s
					col = col.lerp(Color(0.26, 0.05, 0.05), k * 0.85)
					col = col.lerp(Color(0.12, 0.02, 0.02), k * k * 0.5)
			var v: float = clampf(veins[y * size + x], 0.0, 1.0)
			if v > 0.0:
				col = col.lerp(Color(0.13, 0.07, 0.13), v * 0.9)
			col = Color(clampf(col.r * (1.0 + (g - 0.5) * 0.14), 0.0, 1.0), clampf(col.g * (1.0 + (g - 0.5) * 0.14), 0.0, 1.0), clampf(col.b * (1.0 + (g - 0.5) * 0.14), 0.0, 1.0))
			img.set_pixel(x, y, col)
			var h: float = -v * 1.0 + (m - 0.5) * 0.45 + (g - 0.5) * 0.18
			for st: Dictionary in stains:
				var c2: Vector2 = st["c"]
				var r2: float = st["r"]
				var d2: float = pos.distance_to(c2) / r2 + (g - 0.5) * 0.5
				if d2 < 1.0:
					h -= (1.0 - clampf(d2, 0.0, 1.0)) * 0.35
			height[y * size + x] = h

	img.generate_mipmaps()
	var albedo_tex := ImageTexture.create_from_image(img)
	var normal_tex := _normal_from_height(height, size)
	return {"albedo": albedo_tex, "normal": normal_tex}


static func _sow_veins(mask: PackedFloat32Array, size: int, rng: RandomNumberGenerator) -> void:
	var queue: Array = []
	for i in range(30):
		queue.append({
			"p": Vector2(rng.randf_range(0.0, float(size)), rng.randf_range(0.0, float(size))),
			"dir": rng.randf_range(0.0, TAU),
			"steps": int(rng.randf_range(50.0, 150.0)),
			"thick": rng.randf_range(0.8, 2.0),
		})
	var spawned := 0
	while queue.size() > 0 and spawned < 64:
		var w: Dictionary = queue.pop_back()
		spawned += 1
		var p: Vector2 = w["p"]
		var dir: float = w["dir"]
		var steps := int(w["steps"])
		var thick := float(w["thick"])
		for s in range(steps):
			dir += rng.randf_range(-0.38, 0.38)
			p += Vector2(cos(dir), sin(dir)) * 1.4
			_stamp(mask, size, p, thick)
			if rng.randf() < 0.03 and spawned < 64:
				queue.append({
					"p": p,
					"dir": dir + rng.randf_range(0.6, 1.8) * (1.0 if rng.randf() < 0.5 else -1.0),
					"steps": int(rng.randf_range(25.0, 70.0)),
					"thick": thick * 0.65,
				})
				p += Vector2(cos(dir), sin(dir)) * 3.0


static func _stamp(mask: PackedFloat32Array, size: int, p: Vector2, thick: float) -> void:
	var cx := int(p.x)
	var cy := int(p.y)
	var rad := int(ceilf(thick)) + 1
	for oy in range(-rad, rad + 1):
		for ox in range(-rad, rad + 1):
			var x := cx + ox
			var y := cy + oy
			if x < 0 or y < 0 or x >= size or y >= size:
				continue
			var d := Vector2(float(ox) + 0.5 - (p.x - float(cx)), float(oy) + 0.5 - (p.y - float(cy))).length()
			if d > thick:
				continue
			var idx := y * size + x
			var val := (1.0 - d / thick) * 0.95
			if val > mask[idx]:
				mask[idx] = val


static func _normal_from_height(height: PackedFloat32Array, size: int, strength: float = 2.6) -> ImageTexture:
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	for y in range(size):
		for x in range(size):
			var hl: float = height[y * size + (x - 1 + size) % size]
			var hr: float = height[y * size + (x + 1) % size]
			var hu: float = height[((y - 1 + size) % size) * size + x]
			var hd: float = height[((y + 1) % size) * size + x]
			var nx := (hl - hr) * strength
			var ny := (hu - hd) * strength
			var n := Vector3(nx, ny, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
