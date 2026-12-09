extends CanvasLayer
## Controles táctiles para móvil: joystick virtual (izquierda),
## mirar arrastrando (derecha) y botones de interacción.

const JOY_RADIUS := 130.0
const KNOB_RADIUS := 46.0
const LOOK_SENS := 0.005
const MOVE_AREA_RATIO := 0.45

var player: CharacterBody3D

var joy_index := -1
var look_index := -1
var joystick_base := Vector2.ZERO
var joystick_knob := Vector2.ZERO
var look_last := Vector2.ZERO
var move_vec := Vector2.ZERO

var joystick_control: Control
var btn_interact: Button
var btn_light: Button
var btn_sprint: Button


func _ready() -> void:
	layer = 20
	visible = DisplayServer.is_touchscreen_available()
	_build_joystick()
	_build_buttons()


func _build_joystick() -> void:
	joystick_control = Control.new()
	joystick_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	joystick_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick_control.draw.connect(_draw_joystick)
	add_child(joystick_control)


func _draw_joystick() -> void:
	if joy_index == -1:
		return
	joystick_control.draw_circle(joystick_base, JOY_RADIUS, Color(1, 1, 1, 0.05))
	joystick_control.draw_arc(joystick_base, JOY_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.18), 2.0)
	joystick_control.draw_circle(joystick_base, KNOB_RADIUS + 8.0, Color(0.1, 0.1, 0.12, 0.25))
	joystick_control.draw_circle(joystick_knob, KNOB_RADIUS, Color(1, 1, 1, 0.22))


func _make_button(text: String, size_px: int, font_size: int) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(size_px, size_px)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	btn.add_theme_color_override("font_pressed_color", Color(0.9, 0.3, 0.3, 0.9))
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1, 0.8))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.28)
	style.set_corner_radius_all(size_px / 2)
	style.set_border_width_all(2)
	style.border_color = Color(1, 1, 1, 0.16)
	btn.add_theme_stylebox_override("normal", style)
	var style_pressed := style.duplicate()
	style_pressed.bg_color = Color(0.8, 0.2, 0.2, 0.35)
	btn.add_theme_stylebox_override("pressed", style_pressed)
	btn.add_theme_stylebox_override("hover", style)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return btn


func _build_buttons() -> void:
	btn_interact = _make_button("E", 128, 46)
	btn_interact.anchor_left = 1.0
	btn_interact.anchor_right = 1.0
	btn_interact.anchor_top = 1.0
	btn_interact.anchor_bottom = 1.0
	btn_interact.offset_left = -152
	btn_interact.offset_right = -24
	btn_interact.offset_top = -152
	btn_interact.offset_bottom = -24
	btn_interact.pressed.connect(_on_interact)
	add_child(btn_interact)

	btn_light = _make_button("L", 112, 38)
	btn_light.anchor_left = 1.0
	btn_light.anchor_right = 1.0
	btn_light.anchor_top = 1.0
	btn_light.anchor_bottom = 1.0
	btn_light.offset_left = -152
	btn_light.offset_right = -40
	btn_light.offset_top = -296
	btn_light.offset_bottom = -184
	btn_light.pressed.connect(_on_flashlight)
	add_child(btn_light)

	btn_sprint = _make_button(">>", 112, 34)
	btn_sprint.anchor_left = 1.0
	btn_sprint.anchor_right = 1.0
	btn_sprint.anchor_top = 1.0
	btn_sprint.anchor_bottom = 1.0
	btn_sprint.offset_left = -304
	btn_sprint.offset_right = -192
	btn_sprint.offset_top = -168
	btn_sprint.offset_bottom = -56
	btn_sprint.pressed.connect(_on_sprint)
	add_child(btn_sprint)


func _on_interact() -> void:
	if player != null:
		player.request_interact()


func _on_flashlight() -> void:
	if player != null:
		player.toggle_flashlight()


func _on_sprint() -> void:
	if player != null:
		player.touch_sprint = not player.touch_sprint
		btn_sprint.text = ">>" if player.touch_sprint else "»"
		btn_sprint.modulate = Color(1.4, 1.0, 1.0) if player.touch_sprint else Color.WHITE


func _over_button(pos: Vector2) -> bool:
	for btn in [btn_interact, btn_light, btn_sprint]:
		if btn.get_global_rect().has_point(pos):
			return true
	return false


func _input(event: InputEvent) -> void:
	if not visible or player == null or Game.ended:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var vp_size := get_viewport().get_visible_rect().size
			if event.position.x < vp_size.x * MOVE_AREA_RATIO and joy_index == -1:
				joy_index = event.index
				joystick_base = event.position
				joystick_knob = event.position
				joystick_control.queue_redraw()
			elif look_index == -1 and not _over_button(event.position):
				look_index = event.index
				look_last = event.position
		else:
			if event.index == joy_index:
				joy_index = -1
				move_vec = Vector2.ZERO
				joystick_control.queue_redraw()
			elif event.index == look_index:
				look_index = -1
	elif event is InputEventScreenDrag:
		if event.index == joy_index:
			var delta: Vector2 = event.position - joystick_base
			if delta.length() > JOY_RADIUS:
				joystick_base = event.position - delta.normalized() * JOY_RADIUS
				delta = delta.normalized() * JOY_RADIUS
			joystick_knob = event.position
			move_vec = delta / JOY_RADIUS
			joystick_control.queue_redraw()
		elif event.index == look_index:
			var d: Vector2 = event.position - look_last
			look_last = event.position
			player.apply_look(-d.x * LOOK_SENS, d.y * LOOK_SENS)


func _process(_delta: float) -> void:
	if player != null:
		player.touch_move = move_vec if joy_index != -1 else Vector2.ZERO
