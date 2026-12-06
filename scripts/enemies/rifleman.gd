class_name Rifleman
extends Mouse
## Мышь-стрелок: держит дистанцию 150–200 px и раз в 2 с плюёт семечкой.

const PROJECTILE := preload("res://scenes/weapons/projectile.tscn")

var _fire_cd := 0.0
var _strafe := 1.0


func _ready() -> void:
	super._ready()
	_fire_cd = randf_range(1.0, GameState.RIFLEMAN_FIRE_INTERVAL)
	_strafe = [-1.0, 1.0].pick_random()


func _think(delta: float, level: Level) -> Vector2:
	_biting = false
	_fire_cd -= delta
	var player := get_tree().get_first_node_in_group("player") as Player
	var cabinet := get_tree().get_first_node_in_group("cabinet") as Cabinet
	var target: Node2D = null
	if player and not player.dead and global_position.distance_to(player.global_position) < GameState.RIFLEMAN_SIGHT:
		target = player
	elif cabinet:
		target = cabinet
	if target == null:
		return Vector2.ZERO

	var aim_point := target.global_position
	var to := target.global_position - global_position
	var dist := to.length()
	if target is Cabinet:
		dist = (target as Cabinet).distance_to(global_position) + 16.0
	var sees := _line_of_sight(aim_point, target)
	_facing = to
	if sees and dist <= GameState.RIFLEMAN_KEEP.y + 30.0 and _fire_cd <= 0.0:
		_fire_cd = GameState.RIFLEMAN_FIRE_INTERVAL
		_shoot(aim_point)

	if dist > GameState.RIFLEMAN_KEEP.y or not sees:
		return _follow_path(level, target.global_position)
	if dist < GameState.RIFLEMAN_KEEP.x:
		return -to.normalized()  # слишком близко - пятится
	# на нужной дистанции медленно ходит боком
	if get_slide_collision_count() > 0:
		_strafe = -_strafe
	return to.normalized().orthogonal() * _strafe * 0.35


func _shoot(at: Vector2) -> void:
	var pellet := PROJECTILE.instantiate() as Projectile
	var from := global_position
	pellet.setup_enemy(from.direction_to(at), GameState.SEED_SPEED, GameState.SEED_DAMAGE)
	pellet.global_position = from
	get_parent().add_child(pellet)
	Sfx.play_at("sfx_rifleman_shoot", global_position)
	_anim_lock = 0.3
	sprite.play_dir("shoot", at - global_position)


func _line_of_sight(to: Vector2, target: Node2D) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, to, 1 | 64, [get_rid()])
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == target


func score_kind() -> String:
	return "rifleman"
