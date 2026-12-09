extends CanvasLayer
## HUD: viñeta de cordura, mensajes, hint de interacción,
## lectura de notas y pantalla final.

var player: CharacterBody3D
var main: Node3D

var vignette: ColorRect
var vignette_mat: ShaderMaterial
var crosshair: ColorRect
var info_label: Label
var sanity_fill: ColorRect
var sanity_tag: Label
var hint_label: Label
var message_label: Label
var note_panel: PanelContainer
var note_label: Label
var end_overlay: ColorRect
var end_title: Label
var end_reason: Label
var end_stats: Label
var intro_box: VBoxContainer

var _message_time := 0.0
var _intro_time := 9.0


func _ready() -> void:
	_build()
	Game.message_sent.connect(_on_message)
	Game.hint_changed.connect(_on_hint)
	Game.game_ended.connect(_on_game_ended)
	Game.sanity_changed.connect(_on_sanity_changed)


func _build() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint : source_color = vec3(0.0, 0.0, 0.0);
void fragment() {
	vec2 uv = UV - vec2(0.5);
	float d = length(uv) * 2.0;
	float v = smoothstep(0.35, 1.45, d);
	COLOR = vec4(tint, v * intensity);
}
"""
	vignette_mat = ShaderMaterial.new()
	vignette_mat.shader = sh
	vignette = ColorRect.new()
	vignette.material = vignette_mat
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(vignette)

	crosshair = ColorRect.new()
	crosshair.color = Color(1, 1, 1, 0.35)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.anchor_left = 0.5
	crosshair.anchor_right = 0.5
	crosshair.anchor_top = 0.5
	crosshair.anchor_bottom = 0.5
	crosshair.offset_left = -2
	crosshair.offset_right = 2
	crosshair.offset_top = -2
	crosshair.offset_bottom = 2
	add_child(crosshair)

	info_label = _make_label(17, Color(0.75, 0.75, 0.78))
	info_label.anchor_left = 0.0
	info_label.anchor_top = 0.0
	info_label.anchor_right = 0.0
	info_label.anchor_bottom = 0.0
	info_label.offset_left = 18
	info_label.offset_top = 14
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	add_child(info_label)

	var sanity_bg := ColorRect.new()
	sanity_bg.color = Color(0.0, 0.0, 0.0, 0.55)
	sanity_bg.anchor_left = 0.0
	sanity_bg.anchor_top = 0.0
	sanity_bg.anchor_right = 0.0
	sanity_bg.anchor_bottom = 0.0
	sanity_bg.offset_left = 18
	sanity_bg.offset_top = 40
	sanity_bg.offset_right = 18 + 210
	sanity_bg.offset_bottom = 40 + 14
	add_child(sanity_bg)
	sanity_fill = ColorRect.new()
	sanity_fill.color = Color(0.72, 0.78, 0.72)
	sanity_fill.anchor_right = 0.0
	sanity_fill.anchor_bottom = 0.0
	sanity_fill.offset_left = 20
	sanity_fill.offset_top = 42
	sanity_fill.offset_right = 20 + 206
	sanity_fill.offset_bottom = 42 + 10
	add_child(sanity_fill)
	sanity_tag = _make_label(12, Color(0.6, 0.6, 0.62))
	sanity_tag.text = "CORDURA"
	sanity_tag.anchor_left = 0.0
	sanity_tag.anchor_top = 0.0
	sanity_tag.anchor_right = 0.0
	sanity_tag.anchor_bottom = 0.0
	sanity_tag.offset_left = 20
	sanity_tag.offset_top = 54
	add_child(sanity_tag)

	hint_label = _make_label(20, Color(0.85, 0.83, 0.75))
	hint_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint_label.offset_top = -150
	hint_label.offset_bottom = -120
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint_label)

	message_label = _make_label(22, Color(0.9, 0.88, 0.85))
	message_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	message_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	message_label.offset_top = -90
	message_label.offset_bottom = -40
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.custom_minimum_size = Vector2(640, 0)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(message_label)

	note_panel = PanelContainer.new()
	note_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	note_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	note_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	note_panel.custom_minimum_size = Vector2(540, 0)
	note_panel.visible = false
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	note_label = _make_label(22, Color(0.92, 0.9, 0.84))
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_label.custom_minimum_size = Vector2(480, 0)
	margin.add_child(note_label)
	note_panel.add_child(margin)
	add_child(note_panel)

	end_overlay = ColorRect.new()
	end_overlay.color = Color(0, 0, 0, 0.9)
	end_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	end_overlay.visible = false
	add_child(end_overlay)

	var end_box := VBoxContainer.new()
	end_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	end_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	end_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	end_box.alignment = BoxContainer.ALIGNMENT_CENTER
	end_box.add_theme_constant_override("separation", 18)
	end_title = _make_label(62, Color(0.9, 0.12, 0.12))
	end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_reason = _make_label(24, Color(0.8, 0.78, 0.75))
	end_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var again := _make_label(17, Color(0.5, 0.5, 0.55))
	again.text = "Haz clic o toca para despertar de nuevo..."
	again.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_stats = _make_label(19, Color(0.65, 0.6, 0.55))
	end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_box.add_child(end_title)
	end_box.add_child(end_reason)
	end_box.add_child(end_stats)
	end_box.add_child(again)
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 24)
	var retry_btn := _make_menu_button("REINTENTAR")
	retry_btn.pressed.connect(_on_retry)
	btn_row.add_child(retry_btn)
	var menu_btn := _make_menu_button("MENU")
	menu_btn.pressed.connect(_on_menu)
	btn_row.add_child(menu_btn)
	end_box.add_child(btn_row)
	end_overlay.add_child(end_box)

	intro_box = VBoxContainer.new()
	intro_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	intro_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	intro_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	intro_box.alignment = BoxContainer.ALIGNMENT_CENTER
	intro_box.add_theme_constant_override("separation", 14)
	var title := _make_label(96, Color(0.75, 0.1, 0.1))
	title.text = "E C O"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _make_label(20, Color(0.7, 0.68, 0.65))
	sub.text = "Encuentra las %d voces. Bajo una luz encendida estás a salvo.\nWASD moverse · Shift correr · F linterna · E interactuar · Esc liberar el ratón" % Game.TOTAL_NOTES
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_box.add_child(title)
	intro_box.add_child(sub)
	add_child(intro_box)


func _make_label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _on_sanity_changed(_value: float) -> void:
	pass


func _on_message(text: String, duration: float) -> void:
	if duration <= 0.0:
		note_label.text = text + "\n\n[E] para apartar la vista"
		note_panel.visible = true
		message_label.text = ""
		_message_time = 0.0
	else:
		message_label.text = text
		_message_time = duration


func _on_hint(text: String) -> void:
	hint_label.text = text


func _on_game_ended(victory: bool, reason: String) -> void:
	end_overlay.visible = true
	if victory:
		end_title.text = "HAS SALIDO"
		end_title.add_theme_color_override("font_color", Color(0.55, 0.75, 0.45))
	end_reason.text = reason
	if victory:
		var secs := int(float(Time.get_ticks_msec() - Game.start_ms) / 1000.0)
		var new_record: bool = Game.record_escape(Game.is_nightmare(), secs)
		end_stats.text = "Escapaste en %s - %s%s" % [Game.elapsed_text(), Game.difficulty_name(), "  -  ¡NUEVO RECORD!" if new_record else ""]
	else:
		end_stats.text = "Sobreviviste %s - %s" % [Game.elapsed_text(), Game.difficulty_name()]
	message_label.text = ""
	hint_label.text = ""


func _process(delta: float) -> void:
	var fear := 1.0 - Game.sanity / 100.0
	vignette_mat.set_shader_parameter("intensity", 0.25 + fear * 0.75)
	var tint := Color(0, 0, 0).lerp(Color(0.28, 0.0, 0.0), fear)
	vignette_mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	crosshair.color.a = 0.35 if hint_label.text == "" else 0.75

	if player != null and is_instance_valid(player):
		var key_tag: String = "   LLAVE" if Game.has_key else ""
		info_label.text = "Voces %d/%d   Batería %d%%   Aliento %d%%   Cordura %d%%%s" % [
			Game.notes_found, Game.TOTAL_NOTES,
			int(player.battery), int(player.stamina), int(Game.sanity), key_tag
		]
		var frac: float = clampf(Game.sanity / 100.0, 0.0, 1.0)
		sanity_fill.offset_right = sanity_fill.offset_left + 206.0 * frac
		sanity_fill.color = Color(0.72, 0.78, 0.72).lerp(Color(0.75, 0.08, 0.08), 1.0 - frac)
		if note_panel.visible and not player.reading_note:
			note_panel.visible = false

	if _message_time > 0.0:
		_message_time -= delta
		message_label.modulate.a = clampf(_message_time / 0.8, 0.0, 1.0)
		if _message_time <= 0.0:
			message_label.text = ""
			message_label.modulate.a = 1.0

	if _intro_time > 0.0:
		_intro_time -= delta
		if _intro_time < 2.0:
			intro_box.modulate.a = clampf(_intro_time / 2.0, 0.0, 1.0)
		if _intro_time <= 0.0:
			intro_box.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not Game.ended:
		return
	var tapped: bool = event is InputEventMouseButton and event.pressed
	tapped = tapped or (event is InputEventScreenTouch and event.pressed)
	if tapped:
		Game.reset()
		get_tree().reload_current_scene()


func _make_menu_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(240, 64)
	b.add_theme_font_size_override("font_size", 24)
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


func _on_retry() -> void:
	if not Game.ended:
		return
	Game.reset()
	get_tree().reload_current_scene()


func _on_menu() -> void:
	if not Game.ended:
		return
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
