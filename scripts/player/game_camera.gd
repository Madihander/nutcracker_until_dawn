class_name GameCamera
extends Camera2D
## Камера Щелкунчика: чуть выглядывает в сторону курсора и умеет трястись.

const LOOK_AHEAD := 0.22   ## доля расстояния до курсора
const LOOK_MAX := 48.0

var _shake := 0.0
var _shake_time := 0.0


func shake(strength: float, time: float = 0.15) -> void:
	_shake = maxf(_shake, strength)
	_shake_time = maxf(_shake_time, time)


func _process(delta: float) -> void:
	var look := (get_global_mouse_position() - global_position) * LOOK_AHEAD
	var target := look.limit_length(LOOK_MAX)
	if _shake_time > 0.0:
		_shake_time -= delta
		target += Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
		if _shake_time <= 0.0:
			_shake = 0.0
	offset = offset.lerp(target, minf(1.0, delta * 10.0)) if _shake_time <= 0.0 else target
	offset = _keep_inside(offset)


## Godot прибавляет offset уже после границ камеры - сами не даём заглянуть за край карты.
func _keep_inside(off: Vector2) -> Vector2:
	var half := get_viewport_rect().size * 0.5 / zoom
	var lo := Vector2(limit_left, limit_top) + half
	var hi := Vector2(limit_right, limit_bottom) - half
	if lo.x > hi.x or lo.y > hi.y:
		return off
	var base := global_position.clamp(lo, hi)
	return (base + off).clamp(lo, hi) - base
