extends Node3D
## "El Eco": masa oscura con seis ojitos que drena la cordura al acercarse.
## No mata: se disuelve si la alumbras directo un rato, pero regresa.

const BANISH_LIT := 1.4

var player: CharacterBody3D
var main: Node3D
var active := false
var boost := 0.0

var _lit_time := 0.0
var _respawn_t := 0.0
var _anim_t := 0.0
var _warned := false
var _eyes_mat: StandardMaterial3D
var _body: Node3D
var _whisper_player: AudioStreamPlayer3D
var _hiss_player: AudioStreamPlayer3D


func _ready() -> void:
	visible = false
	_build_body()
	Game.notes_changed.connect(_on_notes_changed)


func _build_body() -> void:
	_body = Node3D.new()
	add_child(_body)

	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.015, 0.015, 0.02)
	dark.roughness = 1.0
	dark.rim_enabled = true
	dark.rim = 0.35
	dark.rim_tint = 0.3

	var blob := MeshInstance3D.new()
	var blob_mesh := SphereMesh.new()
	blob_mesh.radius = 0.3
	blob_mesh.height = 1.1
	blob.mesh = blob_mesh
	blob.material_override = dark
	blob.position = Vector3(0, 0.55, 0)
	_body.add_child(blob)

	var lump := MeshInstance3D.new()
	var lump_mesh := SphereMesh.new()
	lump_mesh.radius = 0.2
	lump_mesh.height = 0.4
	lump.mesh = lump_mesh
	lump.material_override = dark
	lump.position = Vector3(0.12, 0.85, 0.05)
	_body.add_child(lump)

	_eyes_mat = StandardMaterial3D.new()
	_eyes_mat.emission_enabled = true
	_eyes_mat.emission = Color(0.85, 0.75, 0.2)
	_eyes_mat.emission_energy_multiplier = 2.0
	_eyes_mat.albedo_color = Color(0.1, 0.09, 0.02)
	for ey in [0.5, 0.66]:
		for ex in [-0.11, 0.0, 0.11]:
			var eye := MeshInstance3D.new()
			var eye_mesh := SphereMesh.new()
			eye_mesh.radius = 0.018
			eye_mesh.height = 0.036
			eye.mesh = eye_mesh
			eye.material_override = _eyes_mat
			eye.position = Vector3(ex, ey, -0.24)
			_body.add_child(eye)

	_whisper_player = AudioStreamPlayer3D.new()
	_whisper_player.stream = AudioGen.whispers(8.0)
	_whisper_player.volume_db = -16.0
	_whisper_player.unit_size = 4.0
	_whisper_player.max_distance = 22.0
	add_child(_whisper_player)

	_hiss_player = AudioStreamPlayer3D.new()
	_hiss_player.stream = AudioGen.hiss()
	_hiss_player.unit_size = 8.0
	_hiss_player.max_distance = 30.0
	add_child(_hiss_player)


func _on_notes_changed(count: int) -> void:
	if count >= 1 and not active and not visible and _respawn_t <= 0.0:
		_spawn_echo()


func _spawn_echo() -> void:
	var candidates: Array[Vector3] = []
	var fallback: Array[Vector3] = []
	var cam_pos: Vector3 = player.camera.global_position
	for cell in main.open_cells:
		var pos: Vector3 = main.cell_to_world(cell)
		pos.y = 0.0
		var dist := cam_pos.distance_to(pos)
		if dist < 9.0 or dist > 16.0:
			continue
		candidates.append(pos)
		if dist > 11.0:
			fallback.append(pos)
	if candidates.is_empty() and not fallback.is_empty():
		candidates = fallback
	if candidates.is_empty():
		_respawn_t = 3.0
		return
	global_position = candidates[randi() % candidates.size()]
	visible = true
	active = true
	_lit_time = 0.0
	_warned = false
	_eyes_mat.emission_energy_multiplier = 2.0
	_whisper_player.play()


func _physics_process(delta: float) -> void:
	if Game.ended or player == null:
		return
	if not active:
		if _respawn_t > 0.0:
			_respawn_t -= delta
			if _respawn_t <= 0.0 and Game.notes_found > 0:
				_spawn_echo()
		return
	_anim_t += delta
	_body.position.y = sin(_anim_t * 1.3) * 0.06
	_body.rotation.y = sin(_anim_t * 0.7) * 0.15

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var d := to_player.length()
	var speed := 1.1
	if player.is_sprinting:
		speed += 0.5
	if Game.is_nightmare():
		speed += 0.25
	speed += boost
	if d > 0.1:
		global_position += to_player.normalized() * speed * delta

	if d < 2.2:
		Game.add_sanity((7.5 if Game.is_nightmare() else 6.0) * delta)
		_eyes_mat.emission_energy_multiplier = 4.0
		if not _warned:
			_warned = true
			Game.send_message("Te esta drenando. Alumbrala.", 3.5)
	elif d > 4.0:
		_warned = false
		_eyes_mat.emission_energy_multiplier = 2.0

	if _player_lights_me():
		_lit_time += delta
		_eyes_mat.emission_energy_multiplier = 2.0 * maxf(0.1, 1.0 - _lit_time / BANISH_LIT)
		if _lit_time >= BANISH_LIT:
			_banish()
	else:
		_lit_time = maxf(0.0, _lit_time - 2.0 * delta)


func _player_lights_me() -> bool:
	if not player.flashlight_on or player.battery <= 0.0:
		return false
	var cam: Camera3D = player.camera
	var cam_pos: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_transform.basis.z
	var to_me := global_position + Vector3.UP * 0.5 - cam_pos
	var dist := to_me.length()
	if dist > 9.0:
		return false
	to_me = to_me.normalized()
	if fwd.dot(to_me) < 0.93:
		return false
	var space := player.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(cam_pos, cam_pos + to_me * dist, 1, [player.get_rid()])
	var hit := space.intersect_ray(query)
	return hit.is_empty()


func _banish() -> void:
	_hiss_player.play()
	visible = false
	active = false
	_lit_time = 0.0
	_respawn_t = randf_range(12.0, 20.0)
	_whisper_player.stop()
	main.flicker_lights()
	Game.send_message("Se disolvio... por ahora.", 2.5)
