extends Node
## Autoload "Game": estado global, cordura, entrada y eventos.

signal sanity_changed(value: float)
signal notes_changed(count: int)
signal message_sent(text: String, duration: float)
signal hint_changed(text: String)
signal game_ended(victory: bool, reason: String)

const TOTAL_NOTES := 5

var sanity := 100.0
var notes_found := 0
var has_key := false
var ended := false
var difficulty := 0
var start_ms := 0


func difficulty_name() -> String:
	return "PESADILLA" if difficulty == 1 else "NORMAL"


func is_nightmare() -> bool:
	return difficulty == 1


func elapsed_text() -> String:
	return format_secs(int(float(Time.get_ticks_msec() - start_ms) / 1000.0))


func _ready() -> void:
	_setup_inputs()
	randomize()
	_load_save()

const SAVE_PATH := "user://eco_save.cfg"
var best_normal := 0
var best_nightmare := 0
var escapes := 0


func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	best_normal = int(cfg.get_value("eco", "best_normal", 0))
	best_nightmare = int(cfg.get_value("eco", "best_nightmare", 0))
	escapes = int(cfg.get_value("eco", "escapes", 0))


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("eco", "best_normal", best_normal)
	cfg.set_value("eco", "best_nightmare", best_nightmare)
	cfg.set_value("eco", "escapes", escapes)
	cfg.save(SAVE_PATH)


func record_escape(nightmare: bool, seconds: int) -> bool:
	escapes += 1
	var new_record := false
	if nightmare:
		if best_nightmare == 0 or seconds < best_nightmare:
			best_nightmare = seconds
			new_record = true
	else:
		if best_normal == 0 or seconds < best_normal:
			best_normal = seconds
			new_record = true
	_save()
	return new_record


func format_secs(total: int) -> String:
	return "%d:%02d" % [total / 60, total % 60]


func best_text() -> String:
	var n := "--:--" if best_normal == 0 else format_secs(best_normal)
	var p := "--:--" if best_nightmare == 0 else format_secs(best_nightmare)
	return "NORMAL %s  |  PESADILLA %s" % [n, p]


func _setup_inputs() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_right", KEY_D)
	_add_key_action("sprint", KEY_SHIFT)
	_add_key_action("interact", KEY_E)
	_add_key_action("flashlight", KEY_F)
	_add_key_action("pause", KEY_ESCAPE)


func _add_key_action(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)


func reset() -> void:
	sanity = 100.0
	notes_found = 0
	has_key = false
	ended = false
	start_ms = Time.get_ticks_msec()


func add_sanity(amount: float) -> void:
	if ended:
		return
	sanity = clampf(sanity + amount, 0.0, 100.0)
	sanity_changed.emit(sanity)
	if sanity <= 0.0:
		end_game(false, "Tu mente se apago. La casa te reclamo.")


func collect_note() -> void:
	notes_found += 1
	notes_changed.emit(notes_found)
	if notes_found >= TOTAL_NOTES:
		message_sent.emit("Las voces ya estan completas. Busca la puerta roja. Ella lo sabe.", 7.0)
	else:
		message_sent.emit("Voz %d de %d recuperada." % [notes_found, TOTAL_NOTES], 4.0)


func notes_left() -> int:
	return TOTAL_NOTES - notes_found


func end_game(victory: bool, reason: String) -> void:
	if ended:
		return
	ended = true
	game_ended.emit(victory, reason)


func send_message(text: String, duration := 4.0) -> void:
	message_sent.emit(text, duration)


func set_hint(text: String) -> void:
	hint_changed.emit(text)


func note_text(index: int) -> String:
	var texts := [
		"\"Hoy volvi a escuchar su voz en la cocina.\nYa no vivo aqui. Llevo anos sin vivir aqui.\"",
		"\"El pasillo del fondo no estaba ayer.\nLo cuento tres veces y siempre da uno mas.\"",
		"\"Si eres yo quien lee esto: no apagues la luz.\nElla solo existe donde no miras.\"",
		"\"Le puse una cama en el cuarto de los espejos.\nCada manana esta hecha. Nadie duerme aqui.\"",
		"\"La puerta roja no lleva afuera.\nLleva a antes de que esto pasara. No mires atras.\"",
	]
	return texts[clampi(index, 0, texts.size() - 1)]
