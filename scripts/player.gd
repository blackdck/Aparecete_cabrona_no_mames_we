extends CharacterBody3D
## Jugador en primera persona: movimiento, linterna, interaccion, cordura.

const WALK_SPEED := 3.1
const SPRINT_SPEED := 5.2
const ACCEL := 11.0
const GRAVITY := 14.0
const MOUSE_SENSITIVITY := 0.0024

var head: Node3D
var camera: Camera3D
var flashlight: SpotLight3D
var glow: OmniLight3D

var flashlight_on := true
var battery := 100.0
var stamina := 100.0
var sanity_in_lamp_light := false
var reading_note := false
var is_sprinting := false
var disturb_time := 0.0
var touch_move := Vector2.ZERO
var touch_sprint := false
var _touch_interact_requests := 0

var _pitch := 0.0
var _bob_time := 0.0
var _step_acc := 0.0
var _whisper_player: AudioStreamPlayer
var _heartbeat_player: AudioStreamPlayer
var _step_player: AudioStreamPlayer3D

var lamps: Array[Node] = []
var exit_door: Node3D
var main: Node3D


func _ready() -> void:
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.7
	shape.shape = capsule
	shape.position = Vector3(0, 0.9, 0)
	add_child(shape)

	head = Node3D.new()
	head.position = Vector3(0, 1.55, 0)
	add_child(head)

	camera = Camera3D.new()
	camera.fov = 78.0
	camera.near = 0.05
	head.add_child(camera)
	camera.current = true

	flashlight = SpotLight3D.new()
	flashlight.spot_range = 15.0
	flashlight.spot_angle = 28.0
	flashlight.spot_angle_attenuation = 1.4
	flashlight.light_energy = 1.7
	flashlight.light_color = Color(1.0, 0.94, 0.82)
	flashlight.shadow_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	flashlight.position = Vector3(0.22, -0.12, 0.0)
	camera.add_child(flashlight)

	glow = OmniLight3D.new()
	glow.omni_range = 3.2
	glow.light_energy = 0.22
	glow.light_color = Color(0.55, 0.62, 0.75)
	camera.add_child(glow)

	_step_player = AudioStreamPlayer3D.new()
	_step_player.stream = AudioGen.footstep()
	_step_player.volume_db = -12.0
	_step_player.unit_size = 6.0
	add_child(_step_player)

	_whisper_player = AudioStreamPlayer.new()
	_whisper_player.stream = AudioGen.whispers()
	_whisper_player.volume_db = -60.0
	add_child(_whisper_player)
	_whisper_player.play()

	_heartbeat_player = AudioStreamPlayer.new()
	_heartbeat_player.stream = AudioGen.heartbeat()
	_heartbeat_player.volume_db = -60.0
	add_child(_heartbeat_player)
	_heartbeat_player.play()

	Game.sanity_changed.connect(_on_sanity_changed)


func _on_sanity_changed(value: float) -> void:
	var fear := 1.0 - value / 100.0
	_heartbeat_player.volume_db = lerpf(-60.0, -6.0, clampf((fear - 0.35) * 2.2, 0.0, 1.0))
	_heartbeat_player.pitch_scale = lerpf(0.9, 1.5, fear)


func _unhandled_input(event: InputEvent) -> void:
	if Game.ended:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		_pitch = clampf(_pitch - event.relative.y * MOUSE_SENSITIVITY, -1.4, 1.4)
		camera.rotation.x = _pitch
	elif event.is_action_pressed("flashlight"):
		toggle_flashlight()
	elif event.is_action_pressed("pause") and not DisplayServer.is_touchscreen_available():
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func toggle_flashlight() -> void:
	if battery > 0.0:
		flashlight_on = not flashlight_on
	else:
		flashlight_on = false


func request_interact() -> void:
	_touch_interact_requests += 1


func apply_look(delta_x: float, delta_y: float) -> void:
	if Game.ended:
		return
	rotate_y(delta_x)
	_pitch = clampf(_pitch - delta_y, -1.4, 1.4)
	camera.rotation.x = _pitch


func _physics_process(delta: float) -> void:
	if Game.ended:
		return
	_update_heartbeat_sanity(delta)
	_update_flashlight(delta)
	_update_lamp_safety()
	_update_stamina(delta)
	_update_movement(delta)
	_update_steps(delta)
	_update_interact()
	_update_audio_mix(delta)


func _update_movement(delta: float) -> void:
	var input_dir := touch_move if touch_move.length() > 0.06 else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var sprinting := (Input.is_action_pressed("sprint") or touch_sprint) and stamina > 1.0 and input_dir.length() > 0.1
	is_sprinting = sprinting
	var speed := SPRINT_SPEED if sprinting else WALK_SPEED
	var wish := (transform.basis * Vector3(input_dir.x, 0, input_dir.y))
	if wish.length() > 0.01:
		wish = wish.normalized()
	velocity.x = move_toward(velocity.x, wish.x * speed, ACCEL * delta * speed)
	velocity.z = move_toward(velocity.z, wish.z * speed, ACCEL * delta * speed)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.2
	move_and_slide()

	if is_on_floor():
		_bob_time += delta * (speed * 2.1 if wish.length() > 0.1 else 0.0)
	var bob := sin(_bob_time) * 0.028
	head.position.y = 1.55 + bob
	camera.rotation.z = sin(_bob_time * 0.5) * 0.004


func _update_steps(delta: float) -> void:
	var planar := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or planar < 0.4:
		_step_acc = 0.55
		return
	_step_acc += planar * delta
	if _step_acc >= 1.4:
		_step_acc = 0.0
		_step_player.pitch_scale = randf_range(0.85, 1.15)
		_step_player.play()


func _update_stamina(delta: float) -> void:
	var sprinting := (Input.is_action_pressed("sprint") or touch_sprint) and Vector2(velocity.x, velocity.z).length() > 3.4
	if sprinting:
		stamina = maxf(0.0, stamina - 22.0 * delta)
	else:
		stamina = minf(100.0, stamina + 14.0 * delta)


func _update_flashlight(delta: float) -> void:
	if flashlight_on:
		battery = maxf(0.0, battery - 0.62 * delta)
	var target_energy := 0.0
	if flashlight_on and battery > 0.0:
		target_energy = 1.7
		if disturb_time > 0.0:
			target_energy = randf_range(0.0, 1.7)
		elif battery < 15.0:
			target_energy = 1.7 * (0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.004)))
	flashlight.light_energy = lerpf(flashlight.light_energy, target_energy, 12.0 * delta)
	glow.light_energy = 0.22 if flashlight.light_energy > 0.4 else 0.1
	disturb_time = maxf(0.0, disturb_time - delta)


func disturb_flashlight(duration := 1.5) -> void:
	disturb_time = maxf(disturb_time, duration)


func _update_lamp_safety() -> void:
	sanity_in_lamp_light = false
	for lamp in lamps:
		if not is_instance_valid(lamp) or not lamp.get("is_on"):
			continue
		var d: float = lamp.global_position.distance_to(global_position + Vector3.UP)
		if d < 5.0:
			sanity_in_lamp_light = true
			break


func _update_heartbeat_sanity(delta: float) -> void:
	var light_on := flashlight_on and battery > 0.0 and flashlight.light_energy > 0.4
	if Game.sanity <= 0.0:
		return
	if sanity_in_lamp_light:
		Game.add_sanity((1.7 if Game.is_nightmare() else 2.1) * delta)
	elif not light_on:
		Game.add_sanity((3.0 if Game.is_nightmare() else 2.3) * delta)


func _update_audio_mix(delta: float) -> void:
	var fear := 1.0 - Game.sanity / 100.0
	_whisper_player.volume_db = lerpf(-60.0, -10.0, fear)
	_whisper_player.pitch_scale = 0.9 + 0.18 * sin(Time.get_ticks_msec() * 0.0007)
	var planar := Vector2(velocity.x, velocity.z).length()
	_whisper_player.pitch_scale *= clampf(1.0 - planar * 0.02, 0.85, 1.0)


func _update_interact() -> void:
	var interact_just := Input.is_action_just_pressed("interact") or _touch_interact_requests > 0
	_touch_interact_requests = 0
	if reading_note:
		Game.set_hint("E - Cerrar")
		if interact_just:
			reading_note = false
			Game.set_hint("")
		return

	var target: Object = null
	var space := get_world_3d().direct_space_state
	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * 2.3
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, [get_rid()])
	var hit := space.intersect_ray(query)
	if hit:
		target = hit.collider

	if target == null:
		Game.set_hint("")
		return

	if target.is_in_group("note"):
		Game.set_hint("E - Leer nota")
		if interact_just:
			_pick_note(target)
	elif target.is_in_group("battery"):
		Game.set_hint("E - Coger bateria")
		if interact_just:
			battery = minf(100.0, battery + 45.0)
			Game.send_message("Bateria repuesta.", 2.5)
			Game.set_hint("")
			target.queue_free()
	elif target.is_in_group("paper"):
		Game.set_hint("E - Leer papel")
		if interact_just:
			var text: String = str(target.get_meta("paper_text"))
			Game.send_message(text, 4.0)
			Game.set_hint("")
			target.queue_free()
	elif target.is_in_group("candle"):
		Game.set_hint("E - Tomar la vela")
		if interact_just:
			Game.add_sanity(25.0)
			Game.send_message("La calma dura poco, pero calma.", 3.0)
			Game.set_hint("")
			target.queue_free()
	elif target.is_in_group("radio"):
		var snd_node: Node = target.get_node_or_null("RadioSnd")
		if target.get_meta("on", false):
			Game.set_hint("E - Apagar la radio")
			if interact_just:
				target.set_meta("on", false)
				if snd_node != null:
					snd_node.stop()
				Game.set_hint("")
		else:
			Game.set_hint("E - Encender la radio")
			if interact_just:
				target.set_meta("on", true)
				if snd_node != null:
					snd_node.play()
				Game.add_sanity(6.0)
				Game.send_message("Estatica con susurros al reves. Algo escucha contigo.", 4.0)
				if main != null and main.entity != null and is_instance_valid(main.entity) and main.entity.has_method("hear_noise"):
					main.entity.hear_noise()
	elif target.is_in_group("key"):
		Game.set_hint("E - Tomar la llave")
		if interact_just:
			Game.has_key = true
			Game.send_message("La llave esta tibia. Ella ya lo sabe.", 4.0)
			Game.set_hint("")
			target.queue_free()
	elif target.is_in_group("exit"):
		if Game.notes_left() > 0:
			Game.set_hint("Sellada. Faltan %d voces." % Game.notes_left())
		elif Game.has_key:
			Game.set_hint("E - Abrir la puerta")
			if interact_just:
				Game.end_game(true, "Saliste. Pero la casa salio contigo.")
		else:
			Game.set_hint("Cerrada con llave. Aparecio con la ultima voz.")


func _pick_note(note: Node) -> void:
	reading_note = true
	Game.set_hint("E - Cerrar")
	Game.add_sanity(15.0)
	var index := 0
	if note.has_meta("note_index"):
		index = int(note.get_meta("note_index"))
	if not note.has_meta("collected"):
		note.set_meta("collected", true)
		Game.collect_note()
		note.visible = false
		var body := note as Node3D
		if body:
			body.get_parent().remove_child(body)
			body.queue_free()
	Game.send_message(Game.note_text(index), 0.0)
