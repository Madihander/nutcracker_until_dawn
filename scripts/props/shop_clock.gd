class_name ShopClock
extends StaticBody2D
## Часы Дроссельмейера - магазин, открыт в перерыве (E).

@onready var sprite: Sprite2D = $Sprite2D
@onready var glow: PointLight2D = get_node_or_null("Glow")


func _ready() -> void:
	add_to_group("interactables")
	add_to_group("shop_clock")


func is_open() -> bool:
	var wm := get_tree().get_first_node_in_group("wave_manager") as WaveManager
	return wm != null and wm.state == WaveManager.State.BREAK


func can_interact(player: Node2D) -> bool:
	return is_open() and player.global_position.distance_to(global_position) < GameState.SHOP_DISTANCE


func interact_hint() -> String:
	return "E: магазин Дроссельмейера"


func interact(_player: Node2D) -> void:
	var ui := get_tree().get_first_node_in_group("shop_ui")
	if ui:
		ui.open()


func _process(_delta: float) -> void:
	var open := is_open()
	# кадры clock.png: 0 - обычные, 1–3 - светятся (маятник)
	sprite.frame = 1 + int(Time.get_ticks_msec() / 250) % 3 if open else 0
	sprite.self_modulate = Color(1.25, 1.15, 0.9) if open else Color.WHITE
