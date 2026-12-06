extends Area2D
## Снежная мина (G): взрыв 48 px, 4 урона, оставляет снег ур.2.

var _arm := GameState.MINE_ARM_TIME
var _done := false

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("mines")
	body_entered.connect(_on_body_entered)
	Sfx.play("sfx_ui_click")


func _process(delta: float) -> void:
	_arm -= delta
	sprite.frame = 1 if _arm <= 0.0 and int(Time.get_ticks_msec() / 300) % 2 == 0 else 0


func _physics_process(_delta: float) -> void:
	if _arm > 0.0 or _done:
		return
	for body in get_overlapping_bodies():
		_on_body_entered(body)


func _on_body_entered(body: Node2D) -> void:
	if _done or _arm > 0.0 or not body.is_in_group("enemies"):
		return
	_done = true
	Combat.explode(global_position, GameState.MINE_RADIUS, GameState.MINE_DAMAGE)
	var level := get_tree().get_first_node_in_group("level") as Level
	if level:
		var c := level.world_to_cell(global_position)
		for d: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var cell := c + d
			if level.is_snowable(cell) and level.snow.get_state(cell) in [SnowGrid.Cell.FLOOR, SnowGrid.Cell.SNOW1, SnowGrid.Cell.WATER, SnowGrid.Cell.ICE]:
				level.snow.set_state(cell, SnowGrid.Cell.SNOW2)
	queue_free()
