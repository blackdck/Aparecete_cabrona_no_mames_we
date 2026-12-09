class_name TextureGen
## Texturas procedurales para toda la casa (sin assets binarios):
## yeso agrietado, tablones de madera, techo manchado, puerta descascarada,
## papel viejo y metal de pilas. Devuelve {albedo, normal} o solo albedo.


static func _noise(seed_val: int, freq: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_val
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = octaves
	return n


static func _h01(x: float, s: float) -> float:
	return fposmod(sin(x * 127.1 + s * 311.7) * 43758.5453, 1.0)


## Caminantes aleatorios sobre una mascara (grietas, rayones, goteos).
static func _walkers(mask: PackedFloat32Array, size: int, rng: RandomNumberGenerator, count: int, min_steps: int, max_steps: int, thick: float, turn: float, step_len: float, branch: float) -> void:
	var queue: Array = []
	for i in range(count):
		queue.append({
			"p": Vector2(rng.randf_range(0.0, float(size)), rng.randf_range(0.0, float(size))),
			"dir": rng.randf_range(0.0, TAU),
			"steps": int(rng.randf_range(float(min_steps), float(max_steps))),
			"thick": thick,
		})
	var spawned := 0
	var cap := count * 2
	while queue.size() > 0 and spawned < cap:
		var w: Dictionary = queue.pop_back()
		spawned += 1
		var p: Vector2 = w["p"]
		var dir: float = w["dir"]
		var steps := int(w["steps"])
		var t := float(w["thick"])
		for s in range(steps):
			dir += rng.randf_range(-turn, turn)
			p += Vector2(cos(dir), sin(dir)) * step_len
			_stamp(mask, size, p, t)
			if rng.randf() < branch and spawned < cap:
				queue.append({
					"p": p,
					"dir": dir + rng.randf_range(0.7, 1.9) * (1.0 if rng.randf() < 0.5 else -1.0),
					"steps": int(float(steps) * rng.randf_range(0.3, 0.6)),
					"thick": t * 0.7,
				})
				p += Vector2(cos(dir), sin(dir)) * step_len * 2.0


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
			var val := 1.0 - d / thick
			if val > mask[idx]:
				mask[idx] = val


static func _blotches(rng: RandomNumberGenerator, size: int, count: int, rmin: float, rmax: float) -> Array:
	var stains: Array = []
	for i in range(count):
		stains.append({
			"c": Vector2(rng.randf_range(0.0, float(size)), rng.randf_range(0.0, float(size))),
			"r": rng.randf_range(rmin, rmax),
			"s": rng.randf_range(0.45, 0.95),
		})
	return stains


## Yeso viejo: moteado, manchas de humedad, goteos y grietas finas.
static func wall(seed_val := 21, size := 256) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var base := _noise(seed_val, 0.014, 4)
	var mott := _noise(seed_val + 13, 0.06, 3)
	var fine := _noise(seed_val + 77, 0.8, 2)

	var streak := PackedFloat32Array()
	streak.resize(size)
	var cur := 0.0
	for x in range(size):
		cur += rng.randf_range(-0.4, 0.4)
		cur = clampf(cur, -1.0, 1.0)
		streak[x] = cur
	for p in range(2):
		for x in range(1, size - 1):
			streak[x] = (streak[x - 1] + streak[x] * 2.0 + streak[x + 1]) * 0.25

	var cracks := PackedFloat32Array()
	cracks.resize(size * size)
	_walkers(cracks, size, rng, 9, 40, 130, 0.7, 0.6, 1.6, 0.06)
	var stains := _blotches(rng, size, 5, float(size) * 0.08, float(size) * 0.2)

	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	var height := PackedFloat32Array()
	height.resize(size * size)
	for y in range(size):
		for x in range(size):
			var b: float = (base.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var m: float = (mott.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var g: float = (fine.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var col := Color(0.30, 0.29, 0.26).lerp(Color(0.20, 0.20, 0.19), b)
			if m > 0.58:
				col = col.lerp(Color(0.15, 0.14, 0.12), clampf((m - 0.58) / 0.3, 0.0, 1.0) * 0.8)
			var pos := Vector2(float(x), float(y))
			for st: Dictionary in stains:
				var c: Vector2 = st["c"]
				var r: float = st["r"]
				var s: float = st["s"]
				var d: float = pos.distance_to(c) / r + (g - 0.5) * 0.55
				if d < 1.0:
					col = col.lerp(Color(0.12, 0.10, 0.08), pow(1.0 - clampf(d, 0.0, 1.0), 1.3) * s * 0.8)
			var drip: float = 1.0 - (streak[x] + 1.0) * 0.5
			col = Color(col.r * (1.0 - drip * 0.22), col.g * (1.0 - drip * 0.22), col.b * (1.0 - drip * 0.24))
			var ck: float = clampf(cracks[y * size + x], 0.0, 1.0)
			if ck > 0.0:
				col = col.lerp(Color(0.07, 0.06, 0.05), ck * 0.9)
			col = Color(clampf(col.r * (1.0 + (g - 0.5) * 0.12), 0.0, 1.0), clampf(col.g * (1.0 + (g - 0.5) * 0.12), 0.0, 1.0), clampf(col.b * (1.0 + (g - 0.5) * 0.12), 0.0, 1.0))
			img.set_pixel(x, y, col)
			height[y * size + x] = -ck * 0.9 + (m - 0.5) * 0.3 + (g - 0.5) * 0.15
	return _finish(img, height, size)


## Piso de tablones de madera vieja con vetas, juntas, nudos y mugre.
static func floor_wood(seed_val := 55, size := 256, plank_px := 42) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var grain := _noise(seed_val, 0.5, 3)
	var grime := _noise(seed_val + 31, 0.045, 3)
	var fine := _noise(seed_val + 77, 0.9, 2)

	var knots := _blotches(rng, size, 4, float(size) * 0.02, float(size) * 0.05)
	var stains := _blotches(rng, size, 4, float(size) * 0.07, float(size) * 0.17)

	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	var height := PackedFloat32Array()
	height.resize(size * size)
	for y in range(size):
		var row := int(float(y) / float(plank_px))
		var local := y - row * plank_px
		var shade: float = 0.75 + _h01(float(row), float(seed_val)) * 0.5
		var joint_x: float = _h01(float(row) + 0.37, float(seed_val) * 1.7) * float(size)
		for x in range(size):
			var v: float = (grain.get_noise_2d(float(x) * 0.16, float(y) * 2.6) + 1.0) * 0.5
			var g: float = (fine.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var gr: float = (grime.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var col := Color(0.24 * shade, 0.17 * shade, 0.12 * shade).lerp(Color(0.34 * shade, 0.25 * shade, 0.17 * shade), v)
			var edge := 1.0
			if local < 2 or local > plank_px - 3:
				edge = 0.0
			var jd := absf(float(x) - joint_x)
			if jd < 1.6:
				edge = minf(edge, 0.15)
			col = col * edge
			var pos := Vector2(float(x), float(y))
			for k: Dictionary in knots:
				var kc: Vector2 = k["c"]
				var kr: float = k["r"]
				var kd: float = pos.distance_to(kc) / kr
				if kd < 1.0:
					var kq: float = pow(1.0 - kd, 2.0)
					col = col.lerp(Color(0.09, 0.06, 0.04), kq * 0.9)
					if kd < 0.35:
						col = col.lerp(Color(0.05, 0.03, 0.02), 0.6)
			for st: Dictionary in stains:
				var c: Vector2 = st["c"]
				var r: float = st["r"]
				var s: float = st["s"]
				var d: float = pos.distance_to(c) / r + (gr - 0.5) * 0.6
				if d < 1.0:
					col = col.lerp(Color(0.10, 0.08, 0.06), pow(1.0 - clampf(d, 0.0, 1.0), 1.4) * s * 0.75)
			col = Color(clampf(col.r * (1.0 + (g - 0.5) * 0.16) * (1.0 - gr * 0.25), 0.0, 1.0), clampf(col.g * (1.0 + (g - 0.5) * 0.16) * (1.0 - gr * 0.25), 0.0, 1.0), clampf(col.b * (1.0 + (g - 0.5) * 0.16) * (1.0 - gr * 0.25), 0.0, 1.0))
			img.set_pixel(x, y, col)
			var h: float = v * 0.25 + (g - 0.5) * 0.12
			if edge < 0.5:
				h -= 1.0
			for k2: Dictionary in knots:
				var kc2: Vector2 = k2["c"]
				var kr2: float = k2["r"]
				if pos.distance_to(kc2) / kr2 < 1.0:
					h -= 0.4
			height[y * size + x] = h
	return _finish(img, height, size)


## Techo: yeso con manchas de humedad en anillos.
static func ceiling(seed_val := 91, size := 128) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var base := _noise(seed_val, 0.03, 3)
	var fine := _noise(seed_val + 77, 0.7, 2)
	var rings := _blotches(rng, size, 5, float(size) * 0.12, float(size) * 0.3)
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	var height := PackedFloat32Array()
	height.resize(size * size)
	for y in range(size):
		for x in range(size):
			var b: float = (base.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var g: float = (fine.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var col := Color(0.26, 0.25, 0.23).lerp(Color(0.17, 0.17, 0.16), b)
			var pos := Vector2(float(x), float(y))
			for st: Dictionary in rings:
				var c: Vector2 = st["c"]
				var r: float = st["r"]
				var s: float = st["s"]
				var d: float = pos.distance_to(c) + (g - 0.5) * 10.0
				var ring: float = exp(-pow((d - r) / (r * 0.28), 2.0))
				var fill: float = 1.0 - clampf(d / (r * 0.55), 0.0, 1.0)
				col = col.lerp(Color(0.16, 0.12, 0.08), clampf(ring + fill * 0.5, 0.0, 1.0) * s * 0.85)
			col = Color(clampf(col.r * (1.0 + (g - 0.5) * 0.1), 0.0, 1.0), clampf(col.g * (1.0 + (g - 0.5) * 0.1), 0.0, 1.0), clampf(col.b * (1.0 + (g - 0.5) * 0.1), 0.0, 1.0))
			img.set_pixel(x, y, col)
			height[y * size + x] = (b - 0.5) * 0.4 + (g - 0.5) * 0.1
	return _finish(img, height, size)


## Puerta de madera pintada de rojo: veta vertical, pintura descascarada,
## rayones y dos paneles hundidos.
static func door(seed_val := 131, size := 256) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var grain := _noise(seed_val, 0.35, 3)
	var chip := _noise(seed_val + 19, 0.09, 3)
	var fine := _noise(seed_val + 77, 0.9, 2)

	var scratch := PackedFloat32Array()
	scratch.resize(size * size)
	_walkers(scratch, size, rng, 7, 30, 90, 0.6, 0.35, 2.2, 0.02)

	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	var height := PackedFloat32Array()
	height.resize(size * size)
	for y in range(size):
		var fy := float(y) / float(size)
		for x in range(size):
			var fx := float(x) / float(size)
			var v: float = (grain.get_noise_2d(float(x) * 0.2, float(y) * 2.2) + 1.0) * 0.5
			var ch: float = (chip.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var g: float = (fine.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var col := Color(0.34, 0.09, 0.07).lerp(Color(0.20, 0.05, 0.05), v)
			if ch > 0.60:
				col = col.lerp(Color(0.36, 0.29, 0.22), clampf((ch - 0.60) / 0.22, 0.0, 1.0))
			var sc: float = clampf(scratch[y * size + x], 0.0, 1.0)
			if sc > 0.0:
				col = col.lerp(Color(0.42, 0.36, 0.28), sc * 0.55)
			var panel := -1.0
			for px0 in [0.14, 0.58]:
				var inside: bool = fx > px0 and fx < px0 + 0.28 and fy > 0.14 and fy < 0.86
				if inside:
					var bx := minf(fx - px0, px0 + 0.28 - fx)
					var by := minf(fy - 0.14, 0.86 - fy)
					var bd := minf(bx, by)
					if bd < 0.02:
						panel = 0.0
					else:
						panel = 1.0
					break
			if panel > 0.5:
				col = col * 1.08
			elif panel >= 0.0:
				col = col * 0.55
			col = Color(clampf(col.r * (1.0 + (g - 0.5) * 0.1), 0.0, 1.0), clampf(col.g * (1.0 + (g - 0.5) * 0.1), 0.0, 1.0), clampf(col.b * (1.0 + (g - 0.5) * 0.1), 0.0, 1.0))
			img.set_pixel(x, y, col)
			var h: float = v * 0.2 + (g - 0.5) * 0.1 - sc * 0.6
			if panel > 0.5:
				h += 0.5
			elif panel >= 0.0:
				h -= 0.6
			height[y * size + x] = h
	return _finish(img, height, size)


## Marco de madera oscura sin pintar.
static func wood_dark(seed_val := 177, size := 128) -> Dictionary:
	var grain := _noise(seed_val, 0.4, 3)
	var fine := _noise(seed_val + 77, 0.9, 2)
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	var height := PackedFloat32Array()
	height.resize(size * size)
	for y in range(size):
		for x in range(size):
			var v: float = (grain.get_noise_2d(float(x) * 0.2, float(y) * 2.4) + 1.0) * 0.5
			var g: float = (fine.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var col := Color(0.16, 0.10, 0.07).lerp(Color(0.08, 0.05, 0.04), v)
			col = Color(clampf(col.r * (1.0 + (g - 0.5) * 0.14), 0.0, 1.0), clampf(col.g * (1.0 + (g - 0.5) * 0.14), 0.0, 1.0), clampf(col.b * (1.0 + (g - 0.5) * 0.14), 0.0, 1.0))
			img.set_pixel(x, y, col)
			height[y * size + x] = v * 0.3 + (g - 0.5) * 0.1
	return _finish(img, height, size)


## Papel viejo con renglones y garabatos (solo albedo).
static func paper(seed_val := 211, size := 64) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var blot := _noise(seed_val, 0.12, 2)
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	var scribble_row := 0
	var dash_left := 0
	for y in range(size):
		var new_line := y % 9 == 4
		if new_line:
			scribble_row += 1
			dash_left = int(_h01(float(scribble_row), float(seed_val)) * float(size) * 0.7) + 4
		for x in range(size):
			var b: float = (blot.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var col := Color(0.87, 0.84, 0.72).lerp(Color(0.72, 0.68, 0.55), b)
			if y % 9 == 4:
				col = col.lerp(Color(0.45, 0.5, 0.6), 0.45)
			if new_line and x >= dash_left and x < dash_left + int(6.0 + _h01(float(x) + float(y), 3.7) * 14.0) and rng.randf() < 0.9:
				col = col.lerp(Color(0.13, 0.12, 0.14), 0.75)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Cuerpo metalico de pila con franja de texto (solo albedo).
static func battery_skin(seed_val := 307, size := 64) -> ImageTexture:
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	for y in range(size):
		for x in range(size):
			var col := Color(0.14, 0.30, 0.15)
			if y < 10:
				col = Color(0.75, 0.75, 0.72)
				if x % 7 < 4 and x > 3 and x < size - 4:
					col = Color(0.1, 0.1, 0.1)
			if x < 2 or x > size - 3:
				col = col * 0.5
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _finish(img: Image, height: PackedFloat32Array, size: int) -> Dictionary:
	img.generate_mipmaps()
	var albedo_tex := ImageTexture.create_from_image(img)
	var normal_tex := SkinGen.normal_from_height(height, size)
	return {"albedo": albedo_tex, "normal": normal_tex}


## Retrato oscuro: cara palida con cuencas vacias y escurrimientos.
static func painting(seed_val := 401, size := 128) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var murk := _noise(seed_val, 0.08, 3)
	var fine := _noise(seed_val + 77, 0.9, 2)
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	for y in range(size):
		for x in range(size):
			var fx := float(x) / float(size)
			var fy := float(y) / float(size)
			var b: float = (murk.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var g: float = (fine.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var col := Color(0.10, 0.09, 0.08).lerp(Color(0.16, 0.14, 0.11), b)
			var dx := (fx - 0.5) / 0.17
			var dy := (fy - 0.42) / 0.25
			if dx * dx + dy * dy < 1.0:
				var shade := 0.55 + b * 0.2 + (g - 0.5) * 0.1
				col = Color(shade * 0.95, shade * 0.92, shade * 0.86)
				var ex := (fx - 0.44) / 0.035
				var ey := (fy - 0.38) / 0.05
				var ex2 := (fx - 0.56) / 0.035
				if ex * ex + ey * ey < 1.0 or ex2 * ex2 + ey * ey < 1.0:
					col = Color(0.04, 0.03, 0.03)
				var mx := (fx - 0.5) / 0.06
				var my := (fy - 0.54) / 0.022
				if mx * mx + my * my < 1.0:
					col = Color(0.06, 0.04, 0.04)
				if (fx > 0.42 and fx < 0.46 or fx > 0.54 and fx < 0.58) and fy > 0.42:
					var drip: float = (fine.get_noise_2d(float(x) * 3.0, float(y) * 0.4) + 1.0) * 0.5
					if drip > 0.55 and fy < 0.42 + drip * 0.5:
						col = Color(0.06, 0.05, 0.05)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func silhouette() -> ImageTexture:
	var w := 128
	var h := 256
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var u: float = (float(x) - 64.0) / 64.0
			var v: float = float(y) / 256.0
			var half := 0.0
			if v < 0.30:
				var head_v: float = clampf(v / 0.30, 0.0, 1.0)
				half = 0.17 * sin(PI * head_v)
			elif v < 0.44:
				half = 0.30 - (v - 0.30) * 0.55
			else:
				half = 0.145 - (v - 0.44) * 0.09
			var a: float = clampf((half - absf(u)) * 22.0, 0.0, 1.0)
			if a > 0.02:
				img.set_pixel(x, y, Color(0.02, 0.015, 0.025, a))
	for e in [[50, 92], [78, 92]]:
		var ex: int = e[0]
		var ey: int = e[1]
		for dy in range(-2, 3):
			for dx in range(-3, 4):
				var px: int = ex + dx
				var py: int = ey + dy
				if px >= 0 and py >= 0 and px < w and py < h:
					if float(dx * dx) / 9.0 + float(dy * dy) / 4.0 <= 1.0:
						img.set_pixel(px, py, Color(0.78, 0.74, 0.6, 0.9))
	return ImageTexture.create_from_image(img)
