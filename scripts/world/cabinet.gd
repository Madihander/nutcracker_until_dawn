class_name Cabinet
extends StaticBody2D
## Сервант - база. 100 HP, 4 кадра повреждений в props/cabinet.png.

signal hp_changed(hp: float, max_hp: float)
signal destroyed

## Размер «тела» для расчёта расстояния до края (px).
@export var body_size := Vector2(46, 30)

var hp := GameState.CABINET_HP
var _frame := 0
var _gnawed := 0.0  ## > 0 - шкаф недавно грызли (для тревоги и звука)

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("cabinet")
	_update()


func damage(amount: float) -> void:
	if hp <= 0.0:
		return
	set_hp(hp - amount * GameState.cabinet_damage_mult())
	_gnawed = 0.5
	Sfx.play_at("sfx_cabinet_hit", global_position, 0.1, 0.5)
	Sfx.loop("sfx_mouse_gnaw", true, -8.0)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and player.global_position.distance_to(global_position) > 320.0:
		Sfx.play("sfx_cabinet_alarm", 0.0, -4.0, 3.0)
	if hp <= 0.0:
		Sfx.play("sfx_cabinet_destroyed")
		Fx.shake(6.0, 0.4)
		destroyed.emit()


func _process(delta: float) -> void:
	if _gnawed > 0.0:
		_gnawed -= delta
		if _gnawed <= 0.0:
			Sfx.loop("sfx_mouse_gnaw", false)


func repair(amount: float) -> void:
	var was := hp
	set_hp(hp + amount)
	if was < GameState.CABINET_HP and hp >= GameState.CABINET_HP:
		Sfx.play("sfx_repair_done")


func is_under_attack() -> bool:
	return _gnawed > 0.0


func set_hp(value: float) -> void:
	hp = clampf(value, 0.0, GameState.CABINET_HP)
	_update()


## Расстояние от точки до края серванта (0 - внутри или вплотную).
func distance_to(world_pos: Vector2) -> float:
	var local := to_local(world_pos).abs() - body_size * 0.5
	return Vector2(maxf(local.x, 0.0), maxf(local.y, 0.0)).length()


func _update() -> void:
	var ratio := hp / GameState.CABINET_HP
	var f := 0 if ratio > 0.75 else 1 if ratio > 0.5 else 2 if ratio > 0.25 else 3
	if f > _frame:
		Sfx.play("sfx_cabinet_crack")
		Fx.shake(3.0, 0.2)
	_frame = f
	sprite.frame = f
	hp_changed.emit(hp, GameState.CABINET_HP)
