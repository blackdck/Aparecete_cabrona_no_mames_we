extends Node3D
## Menu principal: titulo, dificultad, como jugar y salida.
## Todo construido por codigo (sin assets binarios).

var difficulty_btn: Button
var info_box: Label
var _flicker_t := 0.0
var _title: Label
var _drone: AudioStreamPlayer


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.012, 0.012, 0.02)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	add_child(box)

	_title = _make_label(104, Color(0.78, 0.1, 0.1))
	_title.text = "E C O"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)

	var sub := _make_label(22, Color(0.55, 0.52, 0.5))
	sub.text = "un eco no siempre responde solo"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)

	var records := _make_label(16, Color(0.5, 0.46, 0.42))
	records.text = "Mejor escape - %s\nEscapes totales: %d" % [Game.best_text(), Game.escapes]
	records.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(records)

	box.add_child(_spacer(26))

	var play := _make_button("JUGAR", 34)
	play.pressed.connect(_on_play)
	box.add_child(play)

	difficulty_btn = _make_button("DIFICULTAD: NORMAL", 22)
	difficulty_btn.pressed.connect(_on_difficulty)
	box.add_child(difficulty_btn)

	var how := _make_button("COMO JUGAR", 22)
	how.pressed.connect(_on_how)
	box.add_child(how)

	var quit := _make_button("SALIR", 22)
	quit.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(quit)

	info_box = _make_label(17, Color(0.6, 0.58, 0.55))
	info_box.text = "Recupera las %d voces (notas) y escapa por la puerta roja.\n\nTeclado: WASD moverse - Shift correr - F linterna - E interactuar\nCelular: joystick izquierdo - deslizar derecha para mirar - botones en pantalla\n\nBajo una lampara encendida tu cordura se recupera.\nNo dejes que La Figura te alcance. Congelarla con la mirada solo frena un poco." % Game.TOTAL_NOTES
	info_box.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_box.visible = false
	box.add_child(info_box)

	var v := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.012, 0.02)
	v.environment = env
	add_child(v)

	_drone = AudioStreamPlayer.new()
	_drone.stream = AudioGen.drone(9.0)
	_drone.volume_db = -16.0
	add_child(_drone)
	_drone.play()

	if DisplayServer.is_touchscreen_available():
		quit.visible = false


func _make_label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _make_button(text: String, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(320, 56)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color(0.85, 0.82, 0.8))
	b.add_theme_color_override("font_pressed_color", Color(0.9, 0.3, 0.3))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.45, 0.4))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.08, 0.85)
	style.set_corner_radius_all(10)
	style.set_border_width_all(2)
	style.border_color = Color(0.45, 0.1, 0.1, 0.8)
	b.add_theme_stylebox_override("normal", style)
	var pressed := style.duplicate()
	pressed.bg_color = Color(0.16, 0.03, 0.03, 0.9)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover", style)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _on_play() -> void:
	Game.reset()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_difficulty() -> void:
	Game.difficulty = 1 - Game.difficulty
	difficulty_btn.text = "DIFICULTAD: %s" % Game.difficulty_name()
	difficulty_btn.add_theme_color_override("font_color", Color(0.95, 0.3, 0.25) if Game.is_nightmare() else Color(0.85, 0.82, 0.8))


func _on_how() -> void:
	info_box.visible = not info_box.visible


func _process(delta: float) -> void:
	_flicker_t -= delta
	if _flicker_t <= 0.0:
		_flicker_t = randf_range(0.05, 0.3)
		if randf() < 0.82:
			_title.modulate = Color(1, 1, 1)
		else:
			_title.modulate = Color(randf_range(0.3, 0.7), randf_range(0.05, 0.3), randf_range(0.05, 0.3))
