extends OmniLight3D
## Lampara de techo con parpadeo organico. is_on lo consultan otros scripts.

var is_on := true
var dead := false
var forced_off := false
var _t := 1.0
var _flicker_left := 0
var _base_energy := 1.15


func _ready() -> void:
	add_to_group("lamp")
	if randf() < 0.22:
		_flicker_left = 6
	_base_energy = light_energy


func _process(_delta: float) -> void:
	_t -= _delta
	if dead or forced_off:
		visible = false
		light_energy = 0.0
		return
	if _t > 0.0:
		return
	if _flicker_left > 0:
		_flicker_left -= 1
		is_on = randf() > 0.45
		_t = randf_range(0.03, 0.09)
	else:
		is_on = true
		_t = randf_range(1.2, 7.0)
		if randf() < 0.3:
			_flicker_left = randi_range(2, 9)
	visible = is_on
	light_energy = _base_energy if is_on else 0.0


func disturb(count := 26) -> void:
	_flicker_left = count
	_t = 0.0
