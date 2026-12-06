class_name Mouse
extends CharacterBody2D
## Мышь: идёт к шкафу по AStar, кидается на Щелкунчика ближе 80 px, катится по льду, горит.
## Стрелок (rifleman.gd) и громила (brute.tscn) - её варианты.

signal died(mouse: Mouse)

const NUT_SCENE := preload("res://scenes/pickups/nut.tscn")
const REPATH_TIME := 0.5
const WAYPOINT_REACHED := 4.0
const CABINET_BITE_DISTANCE := 8.0
const SEPARATION_RADIUS := 10.0
const ANIMS := {
	"idle": [4.0, true],
	"walk": [12.0, true],
	"bite": [8.0, true],
	"slide": [8.0, true],
	"shoot": [12.0, false],
	"death": [10.0, false],
}
const FALLBACK := {"bite": "walk", "slide": "idle", "shoot": "idle"}
const DEATH_COLORS: Array[Color] = [Color("8e6a4a"), Color("c9a46c"), Color("ffd23f"), Color("7fe0ff")]

@export var max_hp := GameState.MOUSE_HP
@export var speed := GameState.MOUSE_SPEED
@export var nuts_drop := GameState.MOUSE_NUTS
@export var anim_prefix := "res://assets/sprites/mouse/mouse_"
@export var hit_radius := 6.0
## Громила: числа берутся из GameState.BRUTE_* (в brute.tscn стоит только флаг).
@export var brute := false

var bite_mult := 1.0       ## во сколько раз быстрее обычной грызёт шкаф
var knock_taken := 1.0     ## доля отбрасывания, которую мышь получает

## Мыши, призванные королём: бегут только к шкафу и не отвлекаются на Щелкунчика.
var cabinet_only := false
## Охотники из свиты короля: гонятся за Щелкунчиком по всей карте, шкаф не трогают.
var hunter := false

var hp := 0
var dying := false

var _path := PackedVector2Array()
var _path_i := 0
var _repath := 0.0
var _knock := Vector2.ZERO
var _move := Vector2.ZERO
var _slow_time := 0.0
var _bite_cd := 0.0
var _wall_cd := 0.0
var _anim_lock := 0.0
var _facing := Vector2.DOWN
var _biting := false
var _burn_time := 0.0
var _burn_tick := 0.0
var _burn_spread := 0.0
var _flames: CPUParticles2D

@onready var sprite: DirSprite = $Sprite


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("actors")
	if brute:
		max_hp = GameState.BRUTE_HP
		speed = GameState.BRUTE_SPEED
		nuts_drop = GameState.BRUTE_NUTS
		hit_radius = 9.0
		bite_mult = GameState.BRUTE_BITE_MULT
		knock_taken = GameState.BRUTE_KNOCK_TAKEN
	hp = max_hp
	sprite.setup(anim_prefix, ANIMS, FALLBACK)
	_repath = randf() * REPATH_TIME  # чтобы вся стая не пересчитывала путь в один кадр


func _physics_process(delta: float) -> void:
	if dying:
		return
	_bite_cd -= delta
	_slow_time -= delta
	_repath -= delta
	_wall_cd -= delta
	_anim_lock -= delta

	var level := get_tree().get_first_node_in_group("level") as Level
	if _burn_time > 0.0:
		_burn(delta, level)
		if dying:
			return
	var on_ice := level != null and level.snow.is_ice_at(global_position)
	var dir := _think(delta, level)

	var mult := level.snow.speed_mult_at(global_position) if level else 1.0
	if _slow_time > 0.0:
		mult *= 1.0 - GameState.SNOW_HIT_SLOW
	if _burn_time > 0.0:
		mult *= GameState.BURN_SPEED_MULT
	var target := (dir + _separation() * 0.6).limit_length(1.0) * speed * mult
	_move = _move.move_toward(target, GameState.MOUSE_ICE_ACCEL * delta) if on_ice else target
	velocity = _move + _knock
	var knock_speed := _knock.length()
	_knock = _knock.move_toward(Vector2.ZERO, (GameState.MOUSE_KNOCK_DECAY_ICE if on_ice else GameState.MOUSE_KNOCK_DECAY) * delta)
	move_and_slide()
	_check_wall_hit(knock_speed, on_ice)
	if dir != Vector2.ZERO:
		_facing = dir
	_animate()


## Решить, куда идти (единичный вектор или ноль). Здесь же - укусы.
func _think(delta: float, level: Level) -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Player
	var cabinet := get_tree().get_first_node_in_group("cabinet") as Cabinet
	_biting = false
	var chase := hunter and player != null and not player.dead
	chase = chase or not cabinet_only and player != null and not player.dead \
		and global_position.distance_to(player.global_position) < GameState.MOUSE_AGGRO_RADIUS
	if chase:
		var to := player.global_position - global_position
		_facing = to
		if to.length() < GameState.MOUSE_BITE_RANGE:
			_biting = true
			if _bite_cd <= 0.0:
				_bite_cd = 1.0
				Sfx.play_at("sfx_mouse_bite", global_position)
				player.hurt(1, global_position)
			return Vector2.ZERO
		if to.length() > 48.0:
			return _follow_path(level, player.global_position)  # охотник издалека - в обход сугробов
		return to.normalized()
	if cabinet:
		if cabinet.distance_to(global_position) < CABINET_BITE_DISTANCE:
			_biting = true
			_facing = cabinet.global_position - global_position
			cabinet.damage(GameState.MOUSE_BITE_CABINET_PER_SEC * bite_mult * delta)
			return Vector2.ZERO
		return _follow_path(level, cabinet.global_position)
	return Vector2.ZERO


## amount - урон, knockback - импульс отбрасывания (px/с), hit_pos - куда попали.
func take_damage(amount: int, knockback: Vector2 = Vector2.ZERO, _hit_pos: Vector2 = Vector2.INF) -> void:
	if dying:
		return
	hp -= amount
	_knock = knockback * knock_taken
	sprite.modulate = Color(3, 3, 3)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.12)
	if hp <= 0:
		_die()
	else:
		Sfx.play_at("sfx_mouse_hurt", global_position, 0.12)


## Попадание снегом: −30% скорости на 1 с.
func apply_slow(time: float = GameState.SNOW_HIT_SLOW_TIME) -> void:
	_slow_time = time
	sprite.self_modulate = Color(0.7, 0.85, 1.0)
	var tween := create_tween()
	tween.tween_interval(time)
	tween.tween_property(sprite, "self_modulate", Color.WHITE, 0.1)


## Огонь спички: поджечь на time секунд (повторный поджог только продлевает).
func ignite(time: float = GameState.BURN_TIME) -> void:
	if dying:
		return
	if _burn_time <= 0.0:
		_burn_tick = GameState.BURN_TICK * 0.5  # первый ожог почти сразу
		_burn_spread = 0.3
		Sfx.play_at("sfx_mouse_ignite", global_position, 0.1)
	_burn_time = maxf(_burn_time, time)
	if _flames == null:
		_flames = Fx.flames(6.0, 10)
		_flames.position = Vector2(0, -6)
		add_child(_flames)
	_flames.emitting = true


func is_burning() -> bool:
	return _burn_time > 0.0


func _burn(delta: float, level: Level) -> void:
	_burn_time -= delta
	_burn_tick -= delta
	_burn_spread -= delta
	if _burn_spread <= 0.0:
		_burn_spread = 0.3
		if level:
			level.snow.thaw(level.snow.world_to_cell(global_position))
		for other: Node2D in get_tree().get_nodes_in_group("enemies"):
			if other == self or not other is Mouse or (other as Mouse).is_burning():
				continue
			if other.global_position.distance_to(global_position) < GameState.BURN_SPREAD_RADIUS:
				(other as Mouse).ignite()
	if _burn_tick <= 0.0:
		_burn_tick = GameState.BURN_TICK
		take_damage(GameState.BURN_DAMAGE, Vector2.ZERO)
	if _burn_time <= 0.0 and _flames:
		_flames.emitting = false


func _follow_path(level: Level, target: Vector2) -> Vector2:
	if level == null:
		return global_position.direction_to(target)
	if _repath <= 0.0 or _path_i >= _path.size():
		_repath = REPATH_TIME
		_path = level.find_path(global_position, target)
		_path_i = 1 if _path.size() > 1 else 0
	while _path_i < _path.size() and global_position.distance_to(_path[_path_i]) < WAYPOINT_REACHED:
		_path_i += 1
	if _path_i >= _path.size():
		return global_position.direction_to(target)
	return global_position.direction_to(_path[_path_i])


## Мыши слегка расталкивают друг друга, чтобы стая не слипалась в одну точку.
func _separation() -> Vector2:
	var push := Vector2.ZERO
	for other: Node2D in get_tree().get_nodes_in_group("enemies"):
		if other == self:
			continue
		var d := global_position - other.global_position
		var l := d.length()
		if l > 0.01 and l < SEPARATION_RADIUS:
			push += d / l * (1.0 - l / SEPARATION_RADIUS)
	return push


## Отброшенная мышь влетела в стену или мебель: на льду - 2 урона и отскок.
func _check_wall_hit(knock_speed: float, on_ice: bool) -> void:
	if knock_speed < GameState.ICE_WALL_HIT_SPEED or get_slide_collision_count() == 0:
		return
	var n := get_slide_collision(0).get_normal()
	if _knock.dot(n) >= 0.0:
		return
	if on_ice and _wall_cd <= 0.0:
		_wall_cd = 0.4
		Sfx.play_at("sfx_mouse_wall_hit", global_position)
		Fx.shake(1.5, 0.1)
		take_damage(GameState.ICE_WALL_HIT_DAMAGE, _knock.bounce(n) * 0.35)
	else:
		_knock = _knock.slide(n)


func _animate() -> void:
	if _anim_lock > 0.0:
		return
	if _knock.length() > 40.0:
		sprite.play_dir("slide")
	elif _biting:
		sprite.play_dir("bite", _facing)
	elif velocity.length() > 5.0:
		sprite.play_dir("walk", _facing)
	else:
		sprite.play_dir("idle", _facing)


## Ключ GameState.SCORE_KILL: сколько очков за эту мышь.
func score_kind() -> String:
	return "brute" if brute else "mouse"


func _die() -> void:
	dying = true
	_burn_time = 0.0
	if _flames:
		_flames.emitting = false
	remove_from_group("enemies")
	remove_from_group("actors")
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	GameState.add_kill(score_kind(), global_position)
	_drop_nuts.call_deferred()
	died.emit(self)
	Sfx.play_at("sfx_mouse_death", global_position, 0.1)
	Fx.burst(global_position + Vector2(0, -4), DEATH_COLORS, 12)
	Fx.hitstop(0.04)
	if sprite.has_anim("death"):
		sprite.play_dir("death")
		await sprite.animation_finished
	else:
		await sprite.fake_death()
	queue_free()


func _drop_nuts() -> void:
	var count := randi_range(nuts_drop.x, nuts_drop.y)
	for i in count:
		var nut := NUT_SCENE.instantiate() as Node2D
		nut.position = position + Vector2(randf_range(-8, 8), randf_range(-8, 8))
		get_parent().add_child(nut)
	Sfx.play_at("sfx_nut_drop", global_position, 0.1, 0.05)
