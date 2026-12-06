extends Area2D
## Орех Кракатук - падает из Мышиного короля. Подобрал - рассвет.

signal picked

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	Sfx.play("sfx_krakatuk")
	var tween := create_tween().set_loops()
	tween.tween_property(sprite, "position:y", -4.0, 0.5).set_trans(Tween.TRANS_SINE)
	tween.tween_property(sprite, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_SINE)


func _process(_delta: float) -> void:
	sprite.frame = int(Time.get_ticks_msec() / 150) % sprite.hframes
	var player := get_tree().get_first_node_in_group("player") as Player
	if player and global_position.distance_to(player.global_position) < 48.0:
		global_position = global_position.move_toward(player.global_position, 120.0 * get_process_delta_time())


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		set_deferred("monitoring", false)
		picked.emit()
		queue_free()
