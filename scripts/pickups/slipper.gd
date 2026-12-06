extends Area2D
## Туфелька Мари: раз за волну. Взрыв 96 px - 10 урона мышам, королю минус голова.

var _life := GameState.SLIPPER_LIFETIME
var _armed := false
var _carrier: Node2D

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("pickups")
	add_to_group("slipper")
	body_entered.connect(_on_body_entered)
	Sfx.play("sfx_slipper_appear")
	GameState.say("Туфелька Мари! Подбери её, пока светится")


func _process(delta: float) -> void:
	if _armed:
		if is_instance_valid(_carrier):
			global_position = _carrier.global_position + Vector2(0, -30)
		return
	_life -= delta
	sprite.frame = int(_life * 4.0) % 2
	if _life < 4.0:
		sprite.visible = int(_life * 8.0) % 2 == 0
	if _life <= 0.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if _armed or not body is Player:
		return
	_armed = true
	set_deferred("monitoring", false)
	remove_from_group("slipper")
	# туфелька взлетает над головой Щелкунчика, мигает и взрывается
	_carrier = body
	sprite.visible = true
	Sfx.play("sfx_shop_buy")
	var tween := create_tween()
	tween.tween_property(sprite, "modulate", Color(3, 3, 1.5), GameState.SLIPPER_FUSE)
	tween.tween_callback(_explode)


func _explode() -> void:
	Combat.explode(global_position + Vector2(0, 30), GameState.SLIPPER_RADIUS, GameState.SLIPPER_DAMAGE, 260.0,
		"res://assets/fx/fx_slipper_explosion.png", "sfx_slipper_explode", true)
	queue_free()
