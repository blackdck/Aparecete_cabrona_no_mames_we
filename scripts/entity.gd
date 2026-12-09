extends Node3D
## "La Figura": aparece en el rango periférico, se congela si la miras
## y te persigue atravesando paredes cuando la cordura está baja.

enum State { DORMANT, LURKING, FROZEN, HUNTING }

const SEE_DOT := 0.72
const MAX_SEEN_TIME := 3.0

var state: int = State.DORMANT
var player: CharacterBody3D
var main: Node3D
var body: Node3D
var eyes_mat: StandardMaterial3D

var _timer := 5.0
var _seen_time := 0.0
var _unseen_time := 0.0
var _hunt_speed := 2.35
var _sting_player: AudioStreamPlayer
var _head: MeshInstance3D
var _anim_t := 0.0
var _twitch_t := 1.2
var _breath_player: AudioStreamPlayer3D
var _screech_player: AudioStreamPlayer3D
var _rage := 0
var _endless := false


func _ready() -> void:
	visible = false
	_build_body()
	_sting_player = AudioStreamPlayer.new()
	_sting_player.stream = AudioGen.sting()
	_sting_player.volume_db = -6.0
	add_child(_sting_player)
	_screech_player = AudioStreamPlayer3D.new()
	_screech_player.stream = AudioGen.screech()
	_screech_player.unit_size = 9.0
	_screech_player.max_distance = 36.0
	add_child(_screech_player)
	_breath_player = AudioStreamPlayer3D.new()
	_breath_player.stream = AudioGen.breath()
	_breath_player.unit_size = 5.0
	_breath_player.max_distance = 24.0
	_breath_player.volume_db = -7.0
	add_child(_breath_player)
	Game.notes_changed.connect(_on_notes_changed)


func _build_body() -> void:
	body = Node3D.new()
	add_child(body)

	var skin := _skin_material(1337, Color(0.92, 0.9, 0.88))
	var face := _skin_material(404, Color(1.08, 1.04, 1.0))

	var torso := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.2
	capsule.height = 2.1
	torso.mesh = capsule
	torso.material_override = skin
	torso.position = Vector3(0, 1.08, 0)
	body.add_child(torso)

	for side in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = 0.045
		arm_mesh.height = 1.2
		arm.mesh = arm_mesh
		arm.material_override = skin
		arm.position = Vector3(side * 0.26, 1.45, 0)
		arm.rotation.z = side * 0.15
		body.add_child(arm)

	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.12
	sphere.height = 0.24
	head.mesh = sphere
	head.material_override = face
	head.position = Vector3(0, 2.22, 0)
	body.add_child(head)
	_head = head

	var aura := OmniLight3D.new()
	aura.light_color = Color(0.8, 0.06, 0.06)
	aura.light_energy = 0.55
	aura.omni_range = 2.6
	aura.omni_attenuation = 2.0
	aura.position = Vector3(0, 2.0, 0)
	body.add_child(aura)

	eyes_mat = StandardMaterial3D.new()
	eyes_mat.emission_enabled = true
	eyes_mat.emission = Color(0.85, 0.05, 0.05)
	eyes_mat.emission_energy_multiplier = 4.0
	eyes_mat.albedo_color = Color(0.1, 0, 0)
	for offset in [-0.048, 0.048]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.022
		eye_mesh.height = 0.044
		eye.mesh = eye_mesh
		eye.material_override = eyes_mat
		eye.position = Vector3(offset, 2.24, -0.105)
		body.add_child(eye)


func _skin_material(seed_val: int, tint: Color) -> StandardMaterial3D:
	var tex: Dictionary = SkinGen.corpse(seed_val)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = tex["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = tex["normal"]
	mat.normal_scale = 1.5
	mat.roughness = 0.82
	mat.metallic = 0.0
	mat.rim_enabled = true
	mat.rim = 0.45
	mat.rim_tint = 0.7
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.3
	mat.clearcoat_roughness = 0.75
	return mat

func _on_notes_changed(count: int) -> void:
	_rage = count
	_hunt_speed = 2.5 + 0.26 * float(_rage)
	if Game.is_nightmare():
		_hunt_speed += 0.45
	if count >= Game.TOTAL_NOTES and not _endless:
		_endless = true
		_start_final_hunt()


func _start_final_hunt() -> void:
	main.flicker_lights()
	main.whisper_burst()
	Game.add_sanity(-6.0)
	Game.send_message("CORRE.", 5.0)
	if state == State.DORMANT or not visible:
		_spawn_hunt()
	else:
		state = State.HUNTING
		_timer = 9999.0


func _spawn_hunt() -> void:
	var candidates: Array[Vector3] = []
	var fallback: Array[Vector3] = []
	var cam_pos: Vector3 = player.camera.global_position
	var fwd: Vector3 = -player.camera.global_transform.basis.z
	for cell in main.open_cells:
		var pos: Vector3 = main.cell_to_world(cell)
		pos.y = 0.0
		var dist := cam_pos.distance_to(pos)
		if dist < 6.0 or dist > 13.0:
			continue
		var dir := (pos - cam_pos).normalized()
		fallback.append(pos)
		if fwd.dot(dir) < -0.1:
			candidates.append(pos)
	if candidates.is_empty() and not fallback.is_empty():
		candidates = fallback
	if candidates.is_empty():
		_timer = 2.0
		return
	global_position = candidates[randi() % candidates.size()]
	visible = true
	state = State.HUNTING
	_timer = 9999.0
	_screech_player.pitch_scale = randf_range(0.85, 1.0)
	_screech_player.play()
	_breath_player.play()


func _process(delta: float) -> void:
	if not visible or Game.ended:
		return
	_anim_t += delta
	_twitch_t -= delta
	body.rotation.z = sin(_anim_t * 0.6) * 0.02
	body.position.y = sin(_anim_t * 1.7) * 0.012
	if _head != null:
		_head.rotation.z = 0.13 + sin(_anim_t * 0.9) * 0.03
	if _twitch_t <= 0.0:
		_twitch_t = randf_range(0.7, 2.2)
		if _head != null:
			_head.rotation.y = randf_range(-0.55, 0.55)
		if randf() < 0.35:
			body.position.x = randf_range(-0.05, 0.05)
			body.position.z = randf_range(-0.05, 0.05)
		else:
			body.position.x = 0.0
			body.position.z = 0.0


func _physics_process(delta: float) -> void:
	if Game.ended or player == null or main == null:
		return
	match state:
		State.DORMANT:
			_timer -= delta
			if _timer <= 0.0 and (_endless or Game.sanity < 85.0 or _timer < -8.0):
				if _endless:
					_spawn_hunt()
				else:
					_appear()
		State.LURKING:
			_process_lurking(delta)
		State.FROZEN:
			_process_frozen(delta)
		State.HUNTING:
			_process_hunting(delta)


func _appear() -> void:
	var candidates: Array[Vector3] = []
	var fallback: Array[Vector3] = []
	var cam_pos: Vector3 = player.camera.global_position
	var fwd: Vector3 = -player.camera.global_transform.basis.z
	for cell in main.open_cells:
		var pos: Vector3 = main.cell_to_world(cell)
		var flat_dist := Vector2(pos.x - global_position.x, pos.z - global_position.z).length()
		var dist := cam_pos.distance_to(pos)
		if dist < 4.0 or dist > 11.0 or flat_dist < 2.0:
			continue
		var dir := (pos - cam_pos).normalized()
		fallback.append(pos)
		if fwd.dot(dir) < 0.55:
			candidates.append(pos)
	if candidates.is_empty() and not fallback.is_empty():
		candidates = fallback
	if candidates.is_empty():
		_timer = 3.0
		return
	var chosen: Vector3 = candidates[randi() % candidates.size()]
	chosen.y = 0.0
	global_position = chosen
	visible = true
	state = State.LURKING
	_timer = randf_range(13.0, 19.0) + 2.0 * float(_rage)
	_seen_time = 0.0
	_unseen_time = 0.0
	_screech_player.pitch_scale = randf_range(0.9, 1.1)
	_screech_player.play()
	_breath_player.play()
	main.flicker_lights()
	main.whisper_burst()
	Game.add_sanity(-3.0)
	Game.send_message("Algo se materializo cerca.", 3.5)


func _process_lurking(delta: float) -> void:
	_face_player()
	_timer -= delta
	if _player_sees_me():
		state = State.FROZEN
		_seen_time = 0.0
		_unseen_time = 0.0
		_sting_player.pitch_scale = randf_range(0.95, 1.05)
		_sting_player.play()
		player.disturb_flashlight(1.2)
		return
	if global_position.distance_to(player.global_position) < 1.6:
		_caught()
		return
	if _timer <= 0.0:
		if Game.sanity < 42.0 + 8.0 * float(_rage):
			state = State.HUNTING
			_timer = 11.0 + 3.0 * float(_rage)
			Game.send_message("Ya no esta de pie. Viene.", 4.0)
		else:
			_vanish(4.0)


func _process_frozen(delta: float) -> void:
	_face_player()
	if _player_sees_me():
		_unseen_time = 0.0
		_seen_time += delta
		Game.add_sanity(-11.0 * delta)
		eyes_mat.emission_energy_multiplier = 4.0 + 6.0 * (_seen_time / MAX_SEEN_TIME)
		if _breath_player.playing:
			var ramp: float = _seen_time / MAX_SEEN_TIME
			_breath_player.pitch_scale = 1.0 + 0.8 * ramp
			_breath_player.volume_db = -7.0 + 7.0 * ramp
	else:
		_unseen_time += delta
		if _endless:
			var creep_speed := 0.75 if Game.is_nightmare() else 0.4
			global_position += global_position.direction_to(player.global_position) * creep_speed * delta
		if _unseen_time > 0.7:
			state = State.LURKING
			eyes_mat.emission_energy_multiplier = 4.0
			return
	if _seen_time >= MAX_SEEN_TIME:
		_vanish(9.0)
	elif global_position.distance_to(player.global_position) < 1.3:
		_caught()


func _process_hunting(delta: float) -> void:
	_face_player()
	_timer -= delta
	var seen := _player_sees_me()
	if not seen:
		var dir := (player.global_position - global_position)
		dir.y = 0.0
		if dir.length() > 0.1:
			global_position += dir.normalized() * _hunt_speed * delta
		var d := global_position.distance_to(player.global_position)
		if d < 1.4:
			_caught()
			return
	if _timer <= 0.0 and not _endless:
		_vanish(6.0)


func _player_sees_me() -> bool:
	var cam: Camera3D = player.camera
	var cam_pos: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_transform.basis.z
	var target := global_position + Vector3.UP * 1.5
	var to_me := target - cam_pos
	var dist := to_me.length()
	if dist > 28.0:
		return false
	to_me = to_me.normalized()
	if fwd.dot(to_me) < SEE_DOT:
		return false
	var space := player.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(cam_pos, target, 1, [player.get_rid()])
	var hit := space.intersect_ray(query)
	return hit.is_empty()


func _face_player() -> void:
	var dir := player.global_position - global_position
	dir.y = 0.0
	if dir.length() > 0.05:
		var target_yaw := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 6.0 * get_physics_process_delta_time())


func hear_noise() -> void:
	if Game.ended:
		return
	if state == State.DORMANT or state == State.LURKING:
		_timer = minf(_timer, _timer * 0.5 + 1.0)


func _vanish(penalty: float) -> void:
	visible = false
	_breath_player.stop()
	_breath_player.pitch_scale = 1.0
	_breath_player.volume_db = -7.0
	state = State.DORMANT
	if _endless:
		_timer = randf_range(1.5, 2.5) if Game.is_nightmare() else randf_range(2.0, 4.0)
	else:
		_timer = randf_range(11.0, 24.0) * (1.0 - 0.15 * float(_rage))
		if Game.is_nightmare():
			_timer *= 0.8
	eyes_mat.emission_energy_multiplier = 4.0
	Game.add_sanity(-penalty)
	player.disturb_flashlight(1.6)
	main.flicker_lights()
	main.whisper_burst()
	if penalty >= 9.0:
		Game.send_message("No debiste sostenerle la mirada.", 4.0)


func _caught() -> void:
	_face_player()
	_breath_player.stop()
	_sting_player.play()
	Game.end_game(false, "Te alcanzo. Siempre te alcanza donde no miras.")
