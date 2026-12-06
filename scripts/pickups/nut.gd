extends Area2D
## Орех: притягивается с 32 px, исчезает через 20 с.

static var _combo := 0
static var _combo_until := 0

var _life := GameState.NUT_LIFETIME

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("pickups")
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		Sfx.play_at("sfx_nut_vanish", global_position, 0.1, 0.1)
		queue_free()
		return
	if _life < 5.0:
		sprite.visible = int(_life * 8.0) % 2 == 0
	var player := get_tree().get_first_node_in_group("player") as Player
	if player and not player.dead and global_position.distance_to(player.global_position) < GameState.NUT_MAGNET_RADIUS:
		global_position = global_position.move_toward(player.global_position, GameState.NUT_MAGNET_SPEED * delta)


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		var now := Time.get_ticks_msec()
		_combo = _combo + 1 if now < _combo_until else 0
		_combo_until = now + 600
		Sfx.play("sfx_nut_pickup", 0.0, -4.0, 0.0, 1.0 + minf(_combo, 10) * 0.06)
		GameState.add_nuts(1)
		queue_free()
