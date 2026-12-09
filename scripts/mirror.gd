extends Node3D
## Un espejo de la casa. Si lo miras demasiado, el reflejo se adelanta.

var player: CharacterBody3D
var main: Node3D
var sil_mat: StandardMaterial3D

var _show := 0.0
var _cooldown := 8.0
var _announced := false
var _snd: AudioStreamPlayer3D


func _ready() -> void:
	_snd = AudioStreamPlayer3D.new()
	_snd.stream = AudioGen.sting()
	_snd.volume_db = -8.0
	_snd.max_distance = 12.0
	add_child(_snd)


func _physics_process(delta: float) -> void:
	if sil_mat == null:
		return
	if player == null and main != null and is_instance_valid(main):
		player = main.player
	if player == null or not is_instance_valid(player):
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	var to_m: Vector3 = global_position - player.global_position
	to_m.y = 0.0
	var dist := to_m.length()
	var looking: bool = false
	if dist < 3.8 and dist > 0.1:
		var fwd: Vector3 = -player.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		looking = fwd.dot(to_m.normalized()) > 0.72
	if looking and _cooldown <= 0.0 and _show <= 0.0:
		var chance: float = 0.55 if Game.is_nightmare() else 0.4
		if randf() < chance:
			_show = 2.6
			_cooldown = (16.0 + randf() * 18.0) if Game.is_nightmare() else (26.0 + randf() * 22.0)
			_announced = false
			_snd.play()
			Game.add_sanity(-6.0 if Game.is_nightmare() else -4.0)
	if _show > 0.0:
		if not looking:
			_show = minf(_show, 0.35)
		_show -= delta
		var alpha: float = clampf(_show / 1.4, 0.0, 1.0) * 0.95
		sil_mat.albedo_color.a = alpha
		if _show > 1.2 and not _announced:
			_announced = true
			Game.send_message("El reflejo se movio primero.", 3.0)
	else:
		sil_mat.albedo_color.a = 0.0
