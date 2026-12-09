extends Node3D
## Construye la casa (laberinto procedural), el ambiente, el HUD
## y conecta jugador, entidad y estado global.

const UNIT := 2.5
const WALL_H := 3.2
var maze_w := 8
var maze_h := 8

var open_cells: Array[Vector2i] = []
var player: CharacterBody3D
var entity: Node3D
var hud: CanvasLayer
var exit_door: MeshInstance3D
var exit_cell := Vector2i(1, 1)
var exit_mat: StandardMaterial3D
var _ambient_whisper: AudioStreamPlayer
var _event_timer := 10.0
var _snd_creak: AudioStream
var _snd_knock: AudioStream
var _snd_breath: AudioStream
var _snd_footstep: AudioStream
var _beacon_player: AudioStreamPlayer3D
var _beacon_started := false
var _blackout_left := 0.0
var _blocked_cells: Array[Vector2i] = []
var _table_tops: Array[Vector3] = []
var echo: Node3D
var radio: StaticBody3D
var _maze: Array = []
var _half_w := 0.0
var _half_h := 0.0
var _rooms: Array = []


func _ready() -> void:
	Game.reset()
	var method := RenderingServer.get_current_rendering_method()
	var budget := method == "gl_compatibility" or method == "mobile"
	if budget:
		Engine.max_fps = 30
		maze_w = 6
		maze_h = 6
		get_viewport().scaling_3d_scale = 0.7
	_build_environment()
	_generate_maze()
	_build_geometry()
	_place_room_furniture()
	_pick_exit_cell()
	_place_decor()
	_place_lamps()
	_place_pickups()
	_place_exit()
	_spawn_player_and_entity()
	_build_hud()
	_ambient_whisper = AudioStreamPlayer.new()
	_ambient_whisper.stream = AudioGen.whispers(11.0)
	_ambient_whisper.volume_db = -38.0
	add_child(_ambient_whisper)
	_place_radio()
	_snd_creak = AudioGen.creak()
	_snd_knock = AudioGen.knock()
	_snd_breath = AudioGen.breath()
	_snd_footstep = AudioGen.footstep()
	var drone := AudioStreamPlayer.new()
	drone.stream = AudioGen.drone(9.0)
	drone.volume_db = -14.0
	add_child(drone)
	drone.play()
	Game.game_ended.connect(_on_game_ended)
	Game.notes_changed.connect(_on_notes_changed_house)


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var volumetric_ok := RenderingServer.get_current_rendering_method() == "forward_plus"
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.004, 0.004, 0.008)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.16, 0.19, 0.27)
	env.ambient_light_energy = 0.28
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	env.fog_light_color = Color(0.03, 0.03, 0.05)
	env.fog_density = 0.035
	env.volumetric_fog_enabled = volumetric_ok
	env.volumetric_fog_density = 0.028
	env.volumetric_fog_albedo = Color(0.32, 0.34, 0.42)
	env.volumetric_fog_length = 26.0
	we.environment = env
	add_child(we)


func _generate_maze() -> void:
	var size_w := maze_w * 2 + 1
	var size_h := maze_h * 2 + 1
	_maze = []
	for y in size_h:
		var row := []
		row.resize(size_w)
		row.fill(1)
		_maze.append(row)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var visited := {}
	var stack: Array[Vector2i] = [Vector2i(0, 0)]
	visited[Vector2i(0, 0)] = true
	_maze[1][1] = 0
	while not stack.is_empty():
		var cur: Vector2i = stack.back()
		var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		dirs.shuffle()
		var moved := false
		for d in dirs:
			var nxt: Vector2i = cur + d
			if nxt.x < 0 or nxt.y < 0 or nxt.x >= maze_w or nxt.y >= maze_h:
				continue
			if visited.has(nxt):
				continue
			visited[nxt] = true
			_maze[cur.y * 2 + 1 + d.y][cur.x * 2 + 1 + d.x] = 0
			_maze[nxt.y * 2 + 1][nxt.x * 2 + 1] = 0
			stack.append(nxt)
			moved = true
			break
		if not moved:
			stack.pop_back()
	for i in maze_w * 2:
		var wx := rng.randi_range(1, size_w - 2)
		var wy := rng.randi_range(1, size_h - 2)
		if _maze[wy][wx] == 1 and (wx % 2 == 0) != (wy % 2 == 0):
			_maze[wy][wx] = 0
	_carve_rooms(rng)
	for y in size_h:
		for x in size_w:
			if _maze[y][x] == 0:
				open_cells.append(Vector2i(x, y))
	_half_w = size_w * UNIT * 0.5
	_half_h = size_h * UNIT * 0.5


func cell_to_world(cell: Vector2i) -> Vector3:
	return Vector3(
		(cell.x + 0.5) * UNIT - _half_w,
		0.0,
		(cell.y + 0.5) * UNIT - _half_h
	)


func _build_geometry() -> void:
	var wall_tex: Dictionary = TextureGen.wall()
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.5, 0.5, 0.55)
	wall_mat.albedo_texture = wall_tex["albedo"]
	wall_mat.normal_enabled = true
	wall_mat.normal_texture = wall_tex["normal"]
	wall_mat.normal_scale = 1.1
	wall_mat.roughness = 0.92
	wall_mat.uv1_triplanar = true
	var floor_tex: Dictionary = TextureGen.floor_wood()
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.45, 0.42, 0.4)
	floor_mat.albedo_texture = floor_tex["albedo"]
	floor_mat.normal_enabled = true
	floor_mat.normal_texture = floor_tex["normal"]
	floor_mat.normal_scale = 0.9
	floor_mat.roughness = 0.8
	floor_mat.uv1_triplanar = true
	var ceil_tex: Dictionary = TextureGen.ceiling()
	var ceil_mat := StandardMaterial3D.new()
	ceil_mat.albedo_color = Color(0.42, 0.42, 0.45)
	ceil_mat.albedo_texture = ceil_tex["albedo"]
	ceil_mat.normal_enabled = true
	ceil_mat.normal_texture = ceil_tex["normal"]
	ceil_mat.normal_scale = 0.7
	ceil_mat.roughness = 1.0
	ceil_mat.uv1_triplanar = true

	var total_w := (maze_w * 2 + 1) * UNIT
	var total_h := (maze_h * 2 + 1) * UNIT

	_add_box(Vector3(0, -0.15, 0), Vector3(total_w + UNIT, 0.3, total_h + UNIT), floor_mat, true)
	_add_box(Vector3(0, WALL_H + 0.15, 0), Vector3(total_w + UNIT, 0.3, total_h + UNIT), ceil_mat, true)

	var wall_shape := BoxShape3D.new()
	wall_shape.size = Vector3(UNIT, WALL_H, UNIT)
	for y in _maze.size():
		for x in _maze[y].size():
			if _maze[y][x] != 1:
				continue
			var pos := Vector3((x + 0.5) * UNIT - _half_w, WALL_H * 0.5, (y + 0.5) * UNIT - _half_h)
			var body := StaticBody3D.new()
			body.position = pos
			var col := CollisionShape3D.new()
			col.shape = wall_shape
			body.add_child(col)
			var mesh := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(UNIT, WALL_H, UNIT)
			mesh.mesh = box
			mesh.material_override = wall_mat
			body.add_child(mesh)
			add_child(body)


func _add_box(pos: Vector3, size: Vector3, mat: Material, with_collision: bool) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	body.add_child(mesh)
	add_child(body)


func _place_lamps() -> void:
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.82, 0.55)
	bulb_mat.emission_energy_multiplier = 2.2
	bulb_mat.albedo_color = Color(0.3, 0.28, 0.22)
	var lamp_script := preload("res://scripts/flicker_light.gd")
	var method := RenderingServer.get_current_rendering_method()
	var budget := method == "gl_compatibility" or method == "mobile"
	var candidates: Array[Vector2i] = []
	for cell in open_cells:
		if (cell.x + cell.y) % 4 == 0 and randf() <= 0.85:
			candidates.append(cell)
	var cap := 11 if budget else 24
	while candidates.size() > cap:
		candidates.remove_at(randi() % candidates.size())
	var placed := 0
	for cell in candidates:
		placed += 1
		var lamp: OmniLight3D = lamp_script.new()
		lamp.omni_range = 6.5
		lamp.light_energy = 1.15
		lamp.light_color = Color(1.0, 0.78, 0.52)
		lamp.omni_attenuation = 1.6
		lamp.position = cell_to_world(cell) + Vector3(0, WALL_H - 0.35, 0)
		var bulb := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.06
		sphere.height = 0.12
		bulb.mesh = sphere
		bulb.material_override = bulb_mat
		bulb.position = Vector3(0, -0.08, 0)
		lamp.add_child(bulb)
		add_child(lamp)
	if placed < 6:
		for i in 6 - placed:
			var cell := open_cells[randi() % open_cells.size()]
			var lamp: OmniLight3D = lamp_script.new()
			lamp.omni_range = 6.5
			lamp.light_energy = 1.15
			lamp.light_color = Color(1.0, 0.78, 0.52)
			lamp.position = cell_to_world(cell) + Vector3(0, WALL_H - 0.35, 0)
			add_child(lamp)
	for r in _rooms:
		var rect: Rect2i = r
		var cell := Vector2i(rect.position.x + rect.size.x / 2, rect.position.y + rect.size.y / 2)
		var room_lamp: OmniLight3D = lamp_script.new()
		room_lamp.omni_range = 7.5
		room_lamp.light_energy = 1.3
		room_lamp.light_color = Color(1.0, 0.78, 0.52)
		room_lamp.omni_attenuation = 1.6
		room_lamp.position = cell_to_world(cell) + Vector3(0, WALL_H - 0.35, 0)
		var bulb := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.06
		sphere.height = 0.12
		bulb.mesh = sphere
		bulb.material_override = bulb_mat
		bulb.position = Vector3(0, -0.08, 0)
		room_lamp.add_child(bulb)
		add_child(room_lamp)


func _bfs_distances(start: Vector2i) -> Dictionary:
	var dist := {start: 0}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cur + d
			if nxt.x < 0 or nxt.y < 0 or nxt.x >= _maze[0].size() or nxt.y >= _maze.size():
				continue
			if _maze[nxt.y][nxt.x] != 0 or dist.has(nxt):
				continue
			dist[nxt] = dist[cur] + 1
			queue.append(nxt)
	return dist


func _place_radio() -> void:
	if _table_tops.is_empty():
		return
	var top: Vector3 = _table_tops[randi() % _table_tops.size()]
	var body := StaticBody3D.new()
	body.add_to_group("radio")
	body.set_meta("on", false)
	body.position = top + Vector3(0.0, 0.13, 0.0)
	body.rotation.y = randf_range(0.0, TAU)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.5, 0.3, 0.2)
	col.shape = shape
	body.add_child(col)
	var wood_tex: Dictionary = TextureGen.wood_dark()
	var case_mat := StandardMaterial3D.new()
	case_mat.albedo_texture = wood_tex["albedo"]
	case_mat.normal_enabled = true
	case_mat.normal_texture = wood_tex["normal"]
	case_mat.roughness = 0.8
	var case_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.46, 0.26, 0.16)
	case_mesh.mesh = box
	case_mesh.material_override = case_mat
	body.add_child(case_mesh)
	var grill := MeshInstance3D.new()
	var grill_mesh := BoxMesh.new()
	grill_mesh.size = Vector3(0.3, 0.18, 0.02)
	grill.mesh = grill_mesh
	var grill_mat := StandardMaterial3D.new()
	grill_mat.albedo_color = Color(0.08, 0.08, 0.08)
	grill_mat.roughness = 1.0
	grill.material_override = grill_mat
	grill.position = Vector3(0, 0, 0.09)
	body.add_child(grill)
	var knob_mat := StandardMaterial3D.new()
	knob_mat.albedo_color = Color(0.75, 0.72, 0.65)
	knob_mat.metallic = 0.7
	knob_mat.roughness = 0.4
	for kx in [-0.16, 0.16]:
		var knob := MeshInstance3D.new()
		var knob_mesh := CylinderMesh.new()
		knob_mesh.top_radius = 0.025
		knob_mesh.bottom_radius = 0.025
		knob_mesh.height = 0.03
		knob.mesh = knob_mesh
		knob.material_override = knob_mat
		knob.rotation.x = PI / 2
		knob.position = Vector3(float(kx), 0.0, 0.09)
		body.add_child(knob)
	var snd := AudioStreamPlayer3D.new()
	snd.name = "RadioSnd"
	snd.stream = AudioGen.radio_static()
	snd.volume_db = -6.0
	snd.max_distance = 14.0
	snd.unit_size = 5.0
	body.add_child(snd)
	radio = body
	add_child(body)


func _place_pickups() -> void:
	var note_mat := StandardMaterial3D.new()
	note_mat.albedo_color = Color(0.95, 0.93, 0.85)
	note_mat.albedo_texture = TextureGen.paper()
	note_mat.emission_enabled = true
	note_mat.emission = Color(0.9, 0.88, 0.8)
	note_mat.emission_energy_multiplier = 0.22
	var battery_mat := StandardMaterial3D.new()
	battery_mat.albedo_color = Color(1.0, 1.0, 1.0)
	battery_mat.albedo_texture = TextureGen.battery_skin()
	battery_mat.metallic = 0.6
	battery_mat.roughness = 0.45
	battery_mat.emission_enabled = true
	battery_mat.emission = Color(0.1, 0.9, 0.2)
	battery_mat.emission_energy_multiplier = 0.35

	var start := Vector2i(1, 1)
	var dist := _bfs_distances(start)
	var sorted_cells: Array[Vector2i] = []
	for cell in open_cells:
		if dist.has(cell) and cell != start and cell != exit_cell:
			sorted_cells.append(cell)
	sorted_cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return dist[a] > dist[b])

	var chosen: Array[Vector2i] = []
	for cell in sorted_cells:
		if chosen.size() >= Game.TOTAL_NOTES:
			break
		var ok := true
		for c in chosen:
			if absi(c.x - cell.x) + absi(c.y - cell.y) < 6:
				ok = false
				break
		if ok:
			chosen.append(cell)

	if chosen.size() < Game.TOTAL_NOTES:
		for cell in sorted_cells:
			if chosen.size() >= Game.TOTAL_NOTES:
				break
			if not chosen.has(cell):
				chosen.append(cell)

	for i in chosen.size():
		var note := StaticBody3D.new()
		note.add_to_group("note")
		note.set_meta("note_index", i)
		note.position = cell_to_world(chosen[i]) + Vector3(0, 0.04, 0)
		note.rotation.y = randf_range(0.0, TAU)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.5, 0.25, 0.5)
		col.shape = shape
		col.position = Vector3(0, 0.1, 0)
		note.add_child(col)
		var mesh := MeshInstance3D.new()
		var paper := BoxMesh.new()
		paper.size = Vector3(0.28, 0.012, 0.38)
		mesh.mesh = paper
		mesh.material_override = note_mat
		note.add_child(mesh)
		add_child(note)

	var candle_cells := open_cells.duplicate()
	candle_cells.shuffle()
	var placed_candles := 0
	var wax_mat := StandardMaterial3D.new()
	wax_mat.albedo_color = Color(0.85, 0.8, 0.68)
	wax_mat.roughness = 0.6
	var flame_mat := StandardMaterial3D.new()
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(1.0, 0.55, 0.15)
	flame_mat.emission_energy_multiplier = 3.0
	flame_mat.albedo_color = Color(1.0, 0.7, 0.3)
	for cell in candle_cells:
		if placed_candles >= 3:
			break
		if dist.get(cell, 999) < 5 or cell == exit_cell:
			continue
		placed_candles += 1
		var candle := StaticBody3D.new()
		candle.add_to_group("candle")
		candle.position = cell_to_world(cell) + Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4))
		var ccol := CollisionShape3D.new()
		var cshape := BoxShape3D.new()
		cshape.size = Vector3(0.4, 0.5, 0.4)
		ccol.shape = cshape
		ccol.position = Vector3(0, 0.25, 0)
		candle.add_child(ccol)
		var wax := MeshInstance3D.new()
		var wax_mesh := CylinderMesh.new()
		wax_mesh.top_radius = 0.05
		wax_mesh.bottom_radius = 0.06
		wax_mesh.height = 0.24
		wax.mesh = wax_mesh
		wax.material_override = wax_mat
		wax.position = Vector3(0, 0.12, 0)
		candle.add_child(wax)
		var flame := MeshInstance3D.new()
		var flame_mesh := SphereMesh.new()
		flame_mesh.radius = 0.03
		flame_mesh.height = 0.06
		flame.mesh = flame_mesh
		flame.material_override = flame_mat
		flame.position = Vector3(0, 0.29, 0)
		candle.add_child(flame)
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.62, 0.25)
		glow.light_energy = 0.9
		glow.omni_range = 3.5
		glow.omni_attenuation = 1.8
		glow.position = Vector3(0, 0.35, 0)
		candle.add_child(glow)
		add_child(candle)

	var battery_cells := open_cells.duplicate()
	battery_cells.shuffle()
	var placed_batteries := 0
	for cell in battery_cells:
		if placed_batteries >= 3:
			break
		if dist.get(cell, 999) < 3 or cell == exit_cell:
			continue
		placed_batteries += 1
		var battery := StaticBody3D.new()
		battery.add_to_group("battery")
		battery.position = cell_to_world(cell) + Vector3(randf_range(-0.5, 0.5), 0.1, randf_range(-0.5, 0.5))
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.06
		shape.height = 0.24
		col.shape = shape
		battery.add_child(col)
		var mesh := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.05
		cyl.bottom_radius = 0.05
		cyl.height = 0.22
		mesh.mesh = cyl
		mesh.material_override = battery_mat
		battery.add_child(mesh)
		add_child(battery)


func _pick_exit_cell() -> void:
	var start := Vector2i(1, 1)
	var dist := _bfs_distances(start)
	var best := Vector2i(-1, -1)
	var best_d := -1
	for cell in open_cells:
		var wall_neighbor := false
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = cell + d
			if n.x >= 0 and n.y >= 0 and n.x < _maze[0].size() and n.y < _maze.size() and _maze[n.y][n.x] == 1:
				wall_neighbor = true
				break
		if not wall_neighbor:
			continue
		if dist.get(cell, 0) > best_d:
			best_d = dist.get(cell, 0)
			best = cell
	if best.x >= 0:
		exit_cell = best


func _place_exit() -> void:
	var pos_center := cell_to_world(exit_cell)
	var gx := exit_cell.x
	var gy := exit_cell.y
	var dir := Vector3.ZERO
	if gy > 0 and _maze[gy - 1][gx] == 1:
		dir = Vector3(0, 0, -1)
	elif gy < _maze.size() - 1 and _maze[gy + 1][gx] == 1:
		dir = Vector3(0, 0, 1)
	elif gx > 0 and _maze[gy][gx - 1] == 1:
		dir = Vector3(-1, 0, 0)
	elif gx < _maze[gy].size() - 1 and _maze[gy][gx + 1] == 1:
		dir = Vector3(1, 0, 0)
	else:
		dir = Vector3(0, 0, -1)
	var yaw := 0.0
	var offset := Vector3.ZERO
	if dir.z != 0.0:
		yaw = 0.0 if dir.z < 0.0 else PI
		offset = Vector3(0, 0, dir.z * (UNIT * 0.5 - 0.1))
	else:
		yaw = PI / 2
		offset = Vector3(dir.x * (UNIT * 0.5 - 0.1), 0, 0)
	var door_root := Node3D.new()
	door_root.position = pos_center + offset
	door_root.rotation.y = yaw
	var door_tex: Dictionary = TextureGen.door()
	exit_mat = StandardMaterial3D.new()
	exit_mat.albedo_color = Color(0.85, 0.5, 0.5)
	exit_mat.albedo_texture = door_tex["albedo"]
	exit_mat.normal_enabled = true
	exit_mat.normal_texture = door_tex["normal"]
	exit_mat.normal_scale = 1.2
	exit_mat.roughness = 0.7
	exit_mat.emission_enabled = true
	exit_mat.emission = Color(0.8, 0.05, 0.05)
	exit_mat.emission_energy_multiplier = 0.25
	var wood_tex: Dictionary = TextureGen.wood_dark()
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.9, 0.9, 0.9)
	frame_mat.albedo_texture = wood_tex["albedo"]
	frame_mat.normal_enabled = true
	frame_mat.normal_texture = wood_tex["normal"]
	frame_mat.normal_scale = 1.0
	frame_mat.roughness = 0.95
	exit_door = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.3, 2.5, 0.16)
	exit_door.mesh = box
	exit_door.material_override = exit_mat
	exit_door.position = Vector3(0, 1.25, 0)
	door_root.add_child(exit_door)
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var post_mesh := BoxMesh.new()
		post_mesh.size = Vector3(0.14, 2.6, 0.22)
		post.mesh = post_mesh
		post.material_override = frame_mat
		post.position = Vector3(side * 0.72, 1.3, 0)
		door_root.add_child(post)
	var lintel := MeshInstance3D.new()
	var lintel_mesh := BoxMesh.new()
	lintel_mesh.size = Vector3(1.58, 0.14, 0.22)
	lintel.mesh = lintel_mesh
	lintel.material_override = frame_mat
	lintel.position = Vector3(0, 2.56, 0)
	door_root.add_child(lintel)
	var body := StaticBody3D.new()
	body.add_to_group("exit")
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.3, 2.5, 0.16)
	col.shape = shape
	body.add_child(col)
	door_root.add_child(body)
	_beacon_player = AudioStreamPlayer3D.new()
	_beacon_player.stream = AudioGen.beacon()
	_beacon_player.volume_db = -14.0
	_beacon_player.unit_size = 12.0
	_beacon_player.max_distance = 48.0
	_beacon_player.position = Vector3(0, 1.4, 0)
	door_root.add_child(_beacon_player)
	add_child(door_root)


func _spawn_player_and_entity() -> void:
	var player_script := preload("res://scripts/player.gd")
	player = CharacterBody3D.new()
	player.set_script(player_script)
	player.position = cell_to_world(Vector2i(1, 1)) + Vector3(0, 0.15, 0)
	add_child(player)
	player.lamps = get_tree().get_nodes_in_group("lamp")
	player.main = self

	var entity_script := preload("res://scripts/entity.gd")
	entity = entity_script.new()
	entity.position = Vector3(0, 0, 0)
	add_child(entity)
	entity.player = player
	entity.main = self

	var echo_script := preload("res://scripts/echo.gd")
	echo = echo_script.new()
	add_child(echo)
	echo.player = player
	echo.main = self


func _build_hud() -> void:
	var hud_script := preload("res://scripts/hud.gd")
	hud = hud_script.new()
	add_child(hud)
	hud.player = player
	hud.main = self
	var touch_script := preload("res://scripts/touch_controls.gd")
	var touch: CanvasLayer = touch_script.new()
	add_child(touch)
	touch.player = player


func _on_notes_changed_house(count: int) -> void:
	var lamps := get_tree().get_nodes_in_group("lamp")
	var alive: Array = []
	for l in lamps:
		var lamp: OmniLight3D = l
		if lamp.get("dead"):
			continue
		alive.append(lamp)
	alive.shuffle()
	var to_kill := int(ceil(float(alive.size()) * 0.22))
	if alive.size() - to_kill < 2:
		to_kill = maxi(0, alive.size() - 2)
	for i in to_kill:
		var lamp: OmniLight3D = alive[i]
		lamp.set("dead", true)
		lamp.is_on = false
		lamp.visible = false
		lamp.light_energy = 0.0
	if to_kill > 0:
		Game.send_message("La casa se apaga un poco mas.", 3.0)
	if count == 3:
		_blackout()
	elif count == 4:
		whisper_burst()
		flicker_lights()
	if count >= Game.TOTAL_NOTES:
		_spawn_key()


func _spawn_key() -> void:
	var candidates: Array[Vector2i] = []
	for c in open_cells:
		if c != exit_cell and not _blocked_cells.has(c):
			candidates.append(c)
	if candidates.is_empty():
		return
	var cell: Vector2i = candidates[randi() % candidates.size()]
	var key := StaticBody3D.new()
	key.add_to_group("key")
	key.position = cell_to_world(cell) + Vector3(0.0, 0.85, 0.0)
	var kcol := CollisionShape3D.new()
	var kshape := SphereShape3D.new()
	kshape.radius = 0.45
	kcol.shape = kshape
	key.add_child(kcol)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.85, 0.65, 0.2)
	gold.metallic = 0.9
	gold.roughness = 0.25
	gold.emission_enabled = true
	gold.emission = Color(0.9, 0.7, 0.2)
	gold.emission_energy_multiplier = 0.55
	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.07
	ring_mesh.outer_radius = 0.12
	ring.mesh = ring_mesh
	ring.material_override = gold
	ring.position = Vector3(0, 0.06, 0)
	key.add_child(ring)
	var stem := MeshInstance3D.new()
	var stem_mesh := CylinderMesh.new()
	stem_mesh.top_radius = 0.02
	stem_mesh.bottom_radius = 0.02
	stem_mesh.height = 0.22
	stem.mesh = stem_mesh
	stem.material_override = gold
	stem.position = Vector3(0, -0.08, 0)
	key.add_child(stem)
	var tooth := MeshInstance3D.new()
	var tooth_mesh := BoxMesh.new()
	tooth_mesh.size = Vector3(0.05, 0.06, 0.05)
	tooth.mesh = tooth_mesh
	tooth.material_override = gold
	tooth.position = Vector3(0.05, -0.17, 0)
	key.add_child(tooth)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.8, 0.35)
	glow.light_energy = 1.1
	glow.omni_range = 3.5
	key.add_child(glow)
	var snd := AudioStreamPlayer3D.new()
	snd.stream = AudioGen.key_chime()
	snd.volume_db = -4.0
	snd.max_distance = 18.0
	key.add_child(snd)
	add_child(key)
	snd.play()
	get_tree().create_timer(6.0).timeout.connect(func() -> void:
		Game.send_message("Algo cayo en la casa. Suena como metal.", 5.0))


func _blackout() -> void:
	_blackout_left = 3.5
	for l in get_tree().get_nodes_in_group("lamp"):
		var lamp: OmniLight3D = l
		if not lamp.get("dead"):
			lamp.set("forced_off", true)
	Game.send_message("APAGON. Quedate quieto.", 4.0)
	whisper_burst()


func _process(delta: float) -> void:
	if Game.ended:
		return
	if _blackout_left > 0.0:
		_blackout_left -= delta
		if _blackout_left <= 0.0:
			for l in get_tree().get_nodes_in_group("lamp"):
				lamp_set_forced(l, false)
	if exit_mat != null and Game.notes_left() <= 0:
		exit_mat.emission_energy_multiplier = 0.9 + 0.7 * sin(Time.get_ticks_msec() * 0.004)
		if not _beacon_started:
			_beacon_started = true
			_beacon_player.play()
			flicker_lights()
	_event_timer -= delta
	if _event_timer <= 0.0:
		_event_timer = randf_range(22.0, 45.0)
		_ambient_event()
	if radio != null and is_instance_valid(radio) and radio.get_meta("on", false):
		Game.add_sanity(0.5 * delta)
		if echo != null and is_instance_valid(echo):
			echo.boost = 0.7
	elif echo != null and is_instance_valid(echo):
		echo.boost = 0.0


func _ambient_event() -> void:
	var roll := randi() % 7
	match roll:
		0:
			flicker_lights()
			Game.send_message("¿Escuchaste eso?", 3.5)
		1:
			whisper_burst()
		2:
			Game.send_message("Algo se movio al fondo del pasillo.", 3.5)
		3:
			_play_at(_snd_creak, _random_open_pos(), randf_range(-14.0, -6.0), randf_range(0.85, 1.2))
		4:
			_play_at(_snd_knock, _random_open_pos(), randf_range(-10.0, -4.0), randf_range(0.8, 1.15))
		5:
			var pos := _random_open_pos(4.0, 9.0)
			_play_at(_snd_breath, pos, randf_range(-12.0, -6.0), randf_range(0.8, 1.1))
			Game.send_message("Algo respira ahi cerca.", 3.5)
		6:
			var sp := _random_open_pos(3.0, 8.0)
			var steps := randi_range(3, 5)
			for i in steps:
				get_tree().create_timer(float(i) * randf_range(0.3, 0.42)).timeout.connect(_play_at.bind(_snd_footstep, sp, randf_range(-10.0, -5.0), randf_range(0.9, 1.15)))
			if randf() < 0.4:
				Game.send_message("Esos pasos no son tuyos.", 3.5)
	_event_timer = randf_range(14.0, 30.0)


func _random_open_pos(min_d := 0.0, max_d := 999.0) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	for i in 12:
		var cell: Vector2i = open_cells[randi() % open_cells.size()]
		var pos := cell_to_world(cell) + Vector3(0, 1.4, 0)
		if cam == null:
			return pos
		var d := cam.global_position.distance_to(pos)
		if d >= min_d and d <= max_d:
			return pos
	return cell_to_world(open_cells[randi() % open_cells.size()]) + Vector3(0, 1.4, 0)


func _play_at(stream: AudioStream, pos: Vector3, volume_db: float, pitch: float) -> void:
	if stream == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.unit_size = 7.0
	p.max_distance = 34.0
	add_child(p)
	p.position = pos
	p.finished.connect(p.queue_free)
	p.play()


func flicker_lights() -> void:
	for lamp in get_tree().get_nodes_in_group("lamp"):
		if lamp.has_method("disturb"):
			lamp.disturb(randi_range(14, 34))


func whisper_burst() -> void:
	if _ambient_whisper == null:
		return
	_ambient_whisper.volume_db = -8.0
	_ambient_whisper.pitch_scale = randf_range(0.8, 1.2)
	var tween := create_tween()
	tween.tween_property(_ambient_whisper, "volume_db", -38.0, randf_range(2.5, 4.5))


func _on_game_ended(victory: bool, reason: String) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not victory and is_instance_valid(entity):
		entity.visible = true
		var to_player := player.global_position - entity.global_position
		to_player.y = 0.0
		if to_player.length() > 0.1:
			entity.rotation.y = atan2(-to_player.x, -to_player.z)


func lamp_set_forced(l: Node, value: bool) -> void:
	l.set("forced_off", value)


func _carve_rooms(rng: RandomNumberGenerator) -> void:
	var method := RenderingServer.get_current_rendering_method()
	var budget := method == "gl_compatibility" or method == "mobile"
	var count := 2 if budget else 4
	var attempts := 0
	while _rooms.size() < count and attempts < 40:
		attempts += 1
		var w := 3
		if rng.randf() < 0.4:
			w = 5
		var h := 3
		if rng.randf() < 0.4:
			h = 5
		var size_w: int = maze_w * 2 + 1
		var size_h: int = maze_h * 2 + 1
		if w > size_w - 2 or h > size_h - 2:
			continue
		var x0 := rng.randi_range(1, size_w - w - 1)
		var y0 := rng.randi_range(1, size_h - h - 1)
		var rect := Rect2i(x0, y0, w, h)
		var overlaps := false
		for r in _rooms:
			var other: Rect2i = r
			if rect.intersects(other.grow(1)):
				overlaps = true
				break
		if overlaps:
			continue
		_rooms.append(rect)
		for y in range(y0, y0 + h):
			for x in range(x0, x0 + w):
				_maze[y][x] = 0


func _place_room_furniture() -> void:
	if _rooms.is_empty():
		return
	var tex: Dictionary = TextureGen.wood_dark()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.95, 0.95)
	mat.albedo_texture = tex["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = tex["normal"]
	mat.roughness = 0.9
	for r in _rooms:
		var rect: Rect2i = r
		if rect.has_point(Vector2i(1, 1)):
			continue
		var cell := Vector2i(rect.position.x + rect.size.x / 2, rect.position.y + rect.size.y / 2)
		_blocked_cells.append(cell)
		var pos := cell_to_world(cell) + Vector3(randf_range(-0.5, 0.5), 0.0, randf_range(-0.5, 0.5))
		_table_tops.append(pos + Vector3(0.0, 0.8, 0.0))
		_add_box(pos + Vector3(0.0, 0.75, 0.0), Vector3(1.4, 0.1, 0.9), mat, true)
		_add_box(pos + Vector3(-0.55, 0.375, 0.0), Vector3(0.1, 0.75, 0.8), mat, true)
		_add_box(pos + Vector3(0.55, 0.375, 0.0), Vector3(0.1, 0.75, 0.8), mat, true)


func _place_decor() -> void:
	var method := RenderingServer.get_current_rendering_method()
	var budget := method == "gl_compatibility" or method == "mobile"
	var wood_tex: Dictionary = TextureGen.wood_dark()
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.9, 0.9, 0.9)
	wood_mat.albedo_texture = wood_tex["albedo"]
	wood_mat.normal_enabled = true
	wood_mat.normal_texture = wood_tex["normal"]
	wood_mat.roughness = 0.9
	var paper_mat := StandardMaterial3D.new()
	paper_mat.albedo_color = Color(0.9, 0.88, 0.8)
	paper_mat.albedo_texture = TextureGen.paper()

	var faces: Array = []
	for y in _maze.size():
		for x in _maze[y].size():
			if _maze[y][x] != 1:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = Vector2i(x, y) + d
				if n.x >= 0 and n.y >= 0 and n.x < _maze[0].size() and n.y < _maze.size() and _maze[n.y][n.x] == 0:
					faces.append([Vector2i(x, y), d])
	faces.shuffle()
	var painting_count := 5 if budget else 12
	var placed_paintings := 0
	for f in faces:
		if placed_paintings >= painting_count:
			break
		var pair: Array = f
		var wall: Vector2i = pair[0]
		var d: Vector2i = pair[1]
		var open_cell: Vector2i = wall + d
		if _blocked_cells.has(open_cell) or open_cell == exit_cell:
			continue
		var dir3 := Vector3(float(d.x), 0.0, float(d.y))
		var root := Node3D.new()
		root.position = cell_to_world(open_cell) + dir3 * (UNIT * 0.5 - 0.04)
		root.rotation.y = atan2(-dir3.x, -dir3.z)
		root.rotation.z = randf_range(-0.05, 0.05) if randf() > 0.15 else randf_range(0.08, 0.14)
		var frame := MeshInstance3D.new()
		var frame_mesh := BoxMesh.new()
		frame_mesh.size = Vector3(0.72, 0.92, 0.05)
		frame.mesh = frame_mesh
		frame.material_override = wood_mat
		root.add_child(frame)
		var canvas := MeshInstance3D.new()
		var canvas_mesh := BoxMesh.new()
		canvas_mesh.size = Vector3(0.55, 0.75, 0.02)
		canvas.mesh = canvas_mesh
		var paint_mat := StandardMaterial3D.new()
		paint_mat.albedo_texture = TextureGen.painting(randi())
		canvas.material_override = paint_mat
		canvas.position = Vector3(0, 0, -0.035)
		root.add_child(canvas)
		add_child(root)
		placed_paintings += 1

	var mirror_count := 1 if budget else 3
	var mirror_script := preload("res://scripts/mirror.gd")
	var sil_tex: ImageTexture = TextureGen.silhouette()
	var placed_mirrors := 0
	for f in faces:
		if placed_mirrors >= mirror_count:
			break
		var mpair: Array = f
		var mwall: Vector2i = mpair[0]
		var md: Vector2i = mpair[1]
		var mopen: Vector2i = mwall + md
		if _blocked_cells.has(mopen) or mopen == exit_cell:
			continue
		var mdir3 := Vector3(float(md.x), 0.0, float(md.y))
		var mirror := mirror_script.new()
		mirror.position = cell_to_world(mopen) + mdir3 * (UNIT * 0.5 - 0.04)
		mirror.rotation.y = atan2(-mdir3.x, -mdir3.z)
		var mframe := MeshInstance3D.new()
		var mframe_mesh := BoxMesh.new()
		mframe_mesh.size = Vector3(0.78, 1.5, 0.06)
		mframe.mesh = mframe_mesh
		mframe.material_override = wood_mat
		mirror.add_child(mframe)
		var glass := MeshInstance3D.new()
		var glass_mesh := BoxMesh.new()
		glass_mesh.size = Vector3(0.6, 1.32, 0.03)
		glass.mesh = glass_mesh
		var glass_mat := StandardMaterial3D.new()
		glass_mat.albedo_color = Color(0.06, 0.07, 0.08)
		glass_mat.metallic = 0.9
		glass_mat.roughness = 0.12
		glass_mat.emission_enabled = true
		glass_mat.emission = Color(0.25, 0.3, 0.35)
		glass_mat.emission_energy_multiplier = 0.06
		glass.material_override = glass_mat
		glass.position = Vector3(0, 0, 0.02)
		mirror.add_child(glass)
		var sil_node := MeshInstance3D.new()
		var sil_mesh := QuadMesh.new()
		sil_mesh.size = Vector2(0.42, 1.1)
		sil_node.mesh = sil_mesh
		var sil_mat := StandardMaterial3D.new()
		sil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sil_mat.albedo_texture = sil_tex
		sil_mat.albedo_color = Color(1, 1, 1, 0)
		sil_mat.emission_enabled = true
		sil_mat.emission = Color(0.5, 0.1, 0.1)
		sil_mat.emission_energy_multiplier = 0.12
		sil_node.material_override = sil_mat
		sil_node.position = Vector3(0, 0, -0.03)
		mirror.add_child(sil_node)
		mirror.sil_mat = sil_mat
		mirror.main = self
		add_child(mirror)
		placed_mirrors += 1

	var crate_count := 3 if budget else 6
	var crate_cells := open_cells.duplicate()
	crate_cells.shuffle()
	var placed_crates := 0
	for cell in crate_cells:
		if placed_crates >= crate_count:
			break
		if _blocked_cells.has(cell) or cell == exit_cell or cell == Vector2i(1, 1):
			continue
		_blocked_cells.append(cell)
		placed_crates += 1
		var size := randf_range(0.45, 0.7)
		var crate := StaticBody3D.new()
		crate.position = cell_to_world(cell) + Vector3(randf_range(-0.4, 0.4), size * 0.5, randf_range(-0.4, 0.4))
		crate.rotation.y = randf_range(0.0, TAU)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(size, size, size)
		col.shape = shape
		crate.add_child(col)
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(size, size, size)
		mesh.mesh = box
		mesh.material_override = wood_mat
		crate.add_child(mesh)
		add_child(crate)

	var paper_texts := [
		"Se repite el mismo tachon en todas las paginas.",
		"Aqui dibujaron un pasillo que no existe.",
		"La letra es mia. No recuerdo escribir esto.",
		"Falta la mitad del texto. Alguien lo arranco.",
		"Una lista de nombres. El ultimo es el tuyo.",
		"Manchas de cera. Alguien leyo esto con una vela.",
	]
	for top in _table_tops:
		var papers := randi_range(1, 2)
		for i in papers:
			var paper := StaticBody3D.new()
			paper.add_to_group("paper")
			paper.set_meta("paper_text", paper_texts[randi() % paper_texts.size()])
			paper.position = top + Vector3(randf_range(-0.4, 0.4), 0.02, randf_range(-0.2, 0.2))
			paper.rotation.y = randf_range(0.0, TAU)
			var pcol := CollisionShape3D.new()
			var pshape := BoxShape3D.new()
			pshape.size = Vector3(0.36, 0.1, 0.46)
			pcol.shape = pshape
			pcol.position = Vector3(0, 0.05, 0)
			paper.add_child(pcol)
			var mesh := MeshInstance3D.new()
			var paper_mesh := BoxMesh.new()
			paper_mesh.size = Vector3(0.28, 0.012, 0.38)
			mesh.mesh = paper_mesh
			mesh.material_override = paper_mat
			paper.add_child(mesh)
			add_child(paper)
