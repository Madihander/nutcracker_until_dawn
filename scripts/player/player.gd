class_name Player
extends CharacterBody2D
## Щелкунчик: ходьба, сабля и ствол, рывок, снег в ствол, спички, мины, магазин и починка шкафа.

signal dashed(direction: Vector2)
signal weapon_switched(using_gun: bool)

## Под каким углом нарисовано оружие в weapon_*.png (присланный арт - по диагонали вверх-вправо). 0 - если смотрит вправо.
const WEAPON_ART_ANGLE := PI / 4.0
const ANIM_PREFIX := "res://assets/sprites/nutcracker/nutcracker_"
## [fps, зациклить]. Чего нет в assets - подменяется запасной (DirSprite).
const ANIMS := {
	"idle": [3.0, true],
	"walk": [10.0, true],
	"slash": [18.0, false],
	"shoot": [15.0, false],
	"scoop": [12.0, false],
	"throw": [12.0, false],
	"repair": [6.0, true],
	"hurt": [10.0, false],
	"death": [8.0, false],
}
const FALLBACK := {"repair": "idle", "scoop": "idle", "throw": "idle", "slash": "idle", "shoot": "idle"}
const PROJECTILE := preload("res://scenes/weapons/projectile.tscn")
const MINE_SCENE := preload("res://scenes/pickups/snow_mine.tscn")
const SABRE_TEX := preload("res://assets/sprites/weapons/weapon_sabre.png")
const SLASH_FX := "res://assets/fx/fx_slash.png"

var dead := false
var using_gun := false     ## false - сабля в руке
var input_locked := false  ## открыт магазин, диалог, пауза

var _aim := Vector2.RIGHT
var _attack_cd := 0.0
var _iframes := 0.0
var _anim_lock := 0.0
var _knock := Vector2.ZERO   ## отталкивание от удара, затухает
var _stun := 0.0             ## короткая потеря управления после удара
var _dash_time := 0.0        ## > 0 - идёт рывок
var _dash_cd := 0.0
var _dash_dir := Vector2.RIGHT
var _dash_on_ice := false
var _dash_hits: Array[Node] = []
var _ghost_timer := 0.0
var _swing := 0.0            ## доворот сабли во время удара, радианы
var _ram_cd := {}            ## мышь -> время, пока её нельзя снова сбить на льду
var _step_timer := 0.0

@onready var sprite: DirSprite = $Sprite
@onready var hand: Node2D = $Hand
@onready var weapon_sprite: Sprite2D = $Hand/Weapon


func _ready() -> void:
	add_to_group("player")
	add_to_group("actors")
	sprite.setup(ANIM_PREFIX, ANIMS, FALLBACK)
	GameState.inventory_changed.connect(_refresh_weapon)
	_refresh_weapon()


func _unhandled_input(event: InputEvent) -> void:
	if dead or input_locked:
		return
	if event.is_action_pressed("switch_weapon"):
		_set_gun(not using_gun)
	elif event.is_action_pressed("weapon_sabre"):
		_set_gun(false)
	elif event.is_action_pressed("weapon_gun"):
		_set_gun(true)


func _physics_process(delta: float) -> void:
	_attack_cd -= delta
	_anim_lock -= delta
	if _iframes > 0.0:
		_iframes -= delta
		# мигание неуязвимости: полупрозрачный, а не невидимый - игрок не теряет себя в толпе
		sprite.modulate.a = 1.0 if dead or int(_iframes * 20.0) % 2 == 0 else 0.35
		if _iframes <= 0.0:
			sprite.modulate.a = 1.0
	if dead:
		return

	var level := get_tree().get_first_node_in_group("level") as Level
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_stun -= delta
	_dash_cd -= delta
	if _stun > 0.0 or input_locked:
		input = Vector2.ZERO
	var on_ice := level != null and level.snow.is_ice_at(global_position)
	_update_aim()

	if not input_locked and _dash_time <= 0.0 and _stun <= 0.0 and _dash_cd <= 0.0 and Input.is_action_just_pressed("dash"):
		_start_dash(input, on_ice)
	if _dash_time > 0.0:
		_update_dash(delta, on_ice)
		return

	# держать E у шкафа - чинить: в это время не двигаемся и не бьём (риск ради спасения)
	var repairing := not input_locked and Input.is_action_pressed("interact") and _try_repair(delta)
	Sfx.loop("sfx_repair_loop", repairing)
	if repairing:
		input = Vector2.ZERO

	var max_speed := GameState.player_speed()
	if on_ice:
		# лёд: разгон и торможение с инерцией, максималка 130%
		max_speed *= GameState.SNOW_SPEED_MULT[SnowGrid.Cell.ICE]
		velocity = velocity.move_toward(input * max_speed, GameState.ICE_ACCEL * delta)
	else:
		if level:
			max_speed *= level.snow.speed_mult_at(global_position)
		velocity = input * max_speed
	# отталкивание складывается с движением; на льду гаснет медленнее - отлетаешь дальше
	var applied_knock := _knock
	velocity += applied_knock
	var decay := GameState.PLAYER_KNOCK_DECAY_ICE if on_ice else GameState.PLAYER_KNOCK_DECAY
	_knock = _knock.move_toward(Vector2.ZERO, decay * delta)
	move_and_slide()
	if on_ice:
		velocity -= applied_knock  # инерция льда не должна копить отталкивание кадр за кадром
		_ice_slide_ram()
	Sfx.loop("sfx_step_ice_slide", on_ice and velocity.length() > 60.0)
	_footsteps(delta, level, input)

	if not input_locked and not repairing:
		if Input.is_action_pressed("attack") and _attack_cd <= 0.0:
			if using_gun and GameState.gun():
				_shoot()
			else:
				_slash()
		if Input.is_action_just_pressed("reload") and level:
			_reload(level)
		if Input.is_action_just_pressed("use_match") and level:
			_throw_match(level)
		if Input.is_action_just_pressed("place_mine"):
			_place_mine()
		if Input.is_action_just_pressed("interact"):
			_interact()

	_update_anim(input, repairing)


# ---------------------------------------------------------------- урон и жизнь
## from_pos - откуда пришёл удар; Щелкунчика отбрасывает в противоположную сторону.
func hurt(amount: int = 1, from_pos: Vector2 = Vector2.INF) -> void:
	if dead or _iframes > 0.0 or _dash_time > 0.0:
		return
	_iframes = GameState.PLAYER_IFRAMES
	if from_pos != Vector2.INF:
		var away := from_pos.direction_to(global_position)
		if away == Vector2.ZERO:
			away = -aim_dir()
		_knock = away * GameState.PLAYER_HIT_KNOCKBACK
		_stun = GameState.PLAYER_HIT_STUN
	Sfx.play("sfx_player_hurt")
	Fx.shake(4.0, 0.2)
	Fx.burst(global_position + Vector2(0, -10), [Color("d7192e"), Color("ffd23f")], 8)
	GameState.damage_player(amount)
	if GameState.hearts <= 0:
		_die()
	else:
		_play_locked("hurt", 0.2)
		Sfx.loop("sfx_player_lowhp", GameState.hearts == 1, -10.0)


func respawn(pos: Vector2) -> void:
	dead = false
	global_position = pos
	velocity = Vector2.ZERO
	_knock = Vector2.ZERO
	_stun = 0.0
	_dash_time = 0.0
	_dash_cd = 0.0
	_iframes = GameState.PLAYER_IFRAMES
	sprite.modulate = Color.WHITE
	sprite.scale = Vector2.ONE
	sprite.rotation = 0.0
	hand.visible = true
	Sfx.loop("sfx_player_lowhp", false)
	sprite.play_dir("idle")


func aim_dir() -> Vector2:
	return _aim


func is_dashing() -> bool:
	return _dash_time > 0.0


func _die() -> void:
	dead = true
	velocity = Vector2.ZERO
	sprite.modulate.a = 1.0
	hand.visible = false
	Sfx.stop_loops()
	Sfx.play("sfx_player_death")
	Fx.burst(global_position + Vector2(0, -10), [Color("d7192e"), Color("c08a52"), Color("ffd23f")], 18, 110.0)
	if sprite.has_anim("death"):
		sprite.play_dir("death")
	else:
		var tween := create_tween().set_parallel()
		tween.tween_property(sprite, "rotation", PI / 2.0, 0.3)
		tween.tween_property(sprite, "modulate", Color(0.6, 0.6, 0.6), 0.3)


# ---------------------------------------------------------------- прицел и оружие
func _update_aim() -> void:
	var to_mouse := get_global_mouse_position() - (global_position + hand.position)
	if to_mouse.length() > 2.0:
		_aim = to_mouse.normalized()
	if _swing != 0.0:
		_swing = move_toward(_swing, 0.0, get_physics_process_delta_time() * 14.0)
	hand.rotation = _aim.angle() + _swing
	weapon_sprite.flip_v = _aim.x < 0.0
	# арт оружия нарисован по диагонали вверх-вправо - доворачиваем, чтобы ствол смотрел в прицел
	weapon_sprite.rotation = -WEAPON_ART_ANGLE if weapon_sprite.flip_v else WEAPON_ART_ANGLE
	# целимся вверх - ствол за спиной, вниз - перед телом
	var behind := _aim.y < -0.35
	var want := 0 if behind else get_child_count() - 1
	if hand.get_index() != want:
		move_child(hand, want)


func _set_gun(value: bool) -> void:
	if value and GameState.gun() == null:
		GameState.say("Ствола нет: купи у часов Дроссельмейера")
		return
	if value == using_gun:
		return
	using_gun = value
	Sfx.play("sfx_gun_switch")
	_refresh_weapon()
	weapon_switched.emit(using_gun)


func _refresh_weapon() -> void:
	if GameState.gun() == null:
		using_gun = false
	var w := GameState.gun()
	weapon_sprite.texture = w.sprite if using_gun and w else SABRE_TEX
	weapon_sprite.position = Vector2(8, 0)


func _slash() -> void:
	_attack_cd = 1.0 / GameState.SABRE_RATE
	_play_locked("slash", 0.2)
	_swing = deg_to_rad(GameState.SABRE_ARC * 0.5) * (1.0 if randf() < 0.5 else -1.0)
	Fx.strip(SLASH_FX, global_position + hand.position + _aim * 14.0, 0.0, 24.0, _aim.angle())
	var hit := false
	var half_arc := deg_to_rad(GameState.SABRE_ARC * 0.5)
	for e: Node2D in Combat.enemies():
		var to := e.global_position - global_position
		var reach := GameState.SABRE_RANGE + Combat.radius_of(e)
		if to.length() > reach:
			continue
		if to.length() > 8.0 and absf(_aim.angle_to(to)) > half_arc:
			continue
		hit = true
		e.take_damage(GameState.sabre_damage(), to.normalized() * GameState.SABRE_KNOCKBACK, global_position + _aim * GameState.SABRE_RANGE * 0.6)
		Fx.strip("res://assets/fx/fx_sabre_spark.png", e.global_position + Vector2(0, -6), 0.0, 24.0)
	Sfx.play("sfx_sabre_hit" if hit else "sfx_sabre_swing")


func _shoot() -> void:
	var w := GameState.gun()
	if GameState.gun_ammo <= 0:
		_attack_cd = 0.35
		Sfx.play("sfx_gun_empty")
		GameState.say("Пусто! R у снега: набрать снега" if w.ammo_type == "snow" else "Пусто! R: зарядить драже")
		return
	_attack_cd = 1.0 / w.fire_rate
	GameState.use_ammo()
	var muzzle := global_position + _aim * 12.0  # снаряд летит у ног, рисуется на высоте руки
	for i in w.pellets:
		var spread := deg_to_rad(w.spread_deg)
		var angle := randf_range(-spread, spread) * 0.5
		if w.pellets > 1:
			angle = lerpf(-spread * 0.5, spread * 0.5, float(i) / (w.pellets - 1)) + randf_range(-0.05, 0.05)
		var p := PROJECTILE.instantiate() as Projectile
		p.setup_player(w, _aim.rotated(angle))
		p.global_position = muzzle
		get_parent().add_child(p)
	_swing = -0.25  # отдача
	Sfx.play(w.sound, 0.08)
	Fx.shake(w.shake, 0.08)
	_play_locked("shoot", 0.12)


## R: снежный ствол - набрать снег из ближайшей клетки (снимает 1 уровень);
## драже-пушка - зарядить из запаса; без ствола - просто копнуть снег.
func _reload(level: Level) -> void:
	var w := GameState.gun()
	if w and w.ammo_type == "dragee" and using_gun:
		if GameState.refill_dragee():
			Sfx.play("sfx_gun_reload")
			_play_locked("scoop", 0.2)
		else:
			GameState.say("Драже кончились: купи у Дроссельмейера" if GameState.dragees == 0 else "Магазин полон")
		return
	var cell := _snow_cell_near(level)
	if cell == Vector2i(-99999, -99999):
		if w and w.ammo_type == "snow":
			GameState.say("Перезарядка только у снега")
		return
	level.snow.remove_level(cell)
	Fx.strip("res://assets/fx/fx_snow_hit.png", level.cell_to_world(cell), 16.0)
	_play_locked("scoop", 0.25)
	if w and w.ammo_type == "snow" and GameState.refill_snow():
		Sfx.play("sfx_gun_reload")
	else:
		Sfx.play("sfx_snow_scoop")


## Клетка со снегом рядом с Щелкунчиком; приоритет - куда смотрим и где снега больше.
func _snow_cell_near(level: Level) -> Vector2i:
	var best := Vector2i(-99999, -99999)
	var best_score := -INF
	var center := level.world_to_cell(global_position)
	var r := GameState.RELOAD_REACH
	for dx in range(-r, r + 1):
		for dy in range(-r, r + 1):
			var cell := center + Vector2i(dx, dy)
			var s := level.snow.get_state(cell)
			if s < SnowGrid.Cell.SNOW1 or s > SnowGrid.Cell.DRIFT:
				continue
			var to := level.cell_to_world(cell) - global_position
			var score := s * 2.0 + (_aim.dot(to.normalized()) if to.length() > 1.0 else 1.0)
			if score > best_score:
				best_score = score
				best = cell
	return best


func _throw_match(level: Level) -> void:
	if GameState.matches <= 0:
		GameState.say("Спичек нет: +1 каждый час, ещё можно купить у Дроссельмейера")
		Sfx.play("sfx_ui_deny")
		return
	GameState.add_matches(-1)
	var target := global_position + (get_global_mouse_position() - global_position).limit_length(GameState.MATCH_THROW_DISTANCE)
	Sfx.play("sfx_match_strike")
	_play_locked("throw", 0.2)
	var m := Sprite2D.new()
	m.texture = load("res://assets/sprites/projectiles/match.png")
	m.global_position = global_position + hand.position
	m.z_index = 5
	Fx.world().add_child(m)
	var tween := m.create_tween().set_parallel()
	tween.tween_property(m, "global_position", target, 0.3)
	tween.tween_property(m, "rotation", TAU * 2.0, 0.3)
	tween.chain().tween_callback(func() -> void:
		var r := GameState.match_radius()
		level.snow.melt(target, r)
		FirePatch.spawn(target, r, GameState.fire_time())
		Fx.strip("res://assets/fx/fx_melt.png", target, r * 2.0 * GameState.TILE + 16.0, 14.0)
		Sfx.play_at("sfx_snow_melt", target)
		m.queue_free())


func _place_mine() -> void:
	if GameState.mines <= 0:
		GameState.say("Мин нет: купи у Дроссельмейера")
		return
	if get_tree().get_nodes_in_group("mines").size() >= GameState.MINE_MAX:
		GameState.say(tr("На карте уже %d мин") % GameState.MINE_MAX)
		return
	GameState.add_mines(-1)
	var mine := MINE_SCENE.instantiate() as Node2D
	mine.global_position = global_position
	get_parent().add_child(mine)


func _interact() -> void:
	for node: Node in get_tree().get_nodes_in_group("interactables"):
		if node.can_interact(self):
			node.interact(self)
			return


func _try_repair(delta: float) -> bool:
	var cabinet := get_tree().get_first_node_in_group("cabinet") as Cabinet
	if cabinet == null or cabinet.hp >= GameState.CABINET_HP:
		return false
	if cabinet.distance_to(global_position) > GameState.CABINET_REPAIR_DISTANCE:
		return false
	cabinet.repair(GameState.CABINET_REPAIR_PER_SEC * delta)
	return true


# ---------------------------------------------------------------- рывок и лёд
func _start_dash(input: Vector2, on_ice: bool) -> void:
	_dash_dir = input.normalized() if input != Vector2.ZERO else aim_dir()
	_dash_on_ice = on_ice
	_dash_time = GameState.DASH_TIME * (GameState.DASH_ICE_TIME_MULT if on_ice else 1.0)
	_dash_cd = GameState.DASH_COOLDOWN
	_dash_hits.clear()
	_knock = Vector2.ZERO
	_ghost_timer = 0.0
	sprite.play_dir("walk", _dash_dir)
	Sfx.play("sfx_player_dash")
	dashed.emit(_dash_dir)


## Во время рывка скорость постоянная: снег не тормозит, сугробы и стены - останавливают.
func _update_dash(delta: float, on_ice: bool) -> void:
	_dash_time -= delta
	_dash_on_ice = _dash_on_ice or on_ice
	velocity = _dash_dir * (GameState.DASH_DISTANCE / GameState.DASH_TIME)
	move_and_slide()
	_ghost_timer -= delta
	if _ghost_timer <= 0.0:
		_ghost_timer = 0.03
		_spawn_ghost()
	if _dash_on_ice:
		_ice_ram()
	if _dash_time <= 0.0:
		# на льду рывок переходит в скольжение на максималке, на полу - резкая остановка
		var ice_max := GameState.player_speed() * GameState.SNOW_SPEED_MULT[SnowGrid.Cell.ICE]
		velocity = _dash_dir * ice_max if on_ice else Vector2.ZERO


func _ice_ram() -> void:
	for enemy: Node2D in Combat.enemies():
		if enemy in _dash_hits:
			continue
		if enemy.global_position.distance_to(global_position) < GameState.DASH_RAM_RADIUS + Combat.radius_of(enemy) - 6.0:
			_dash_hits.append(enemy)
			enemy.take_damage(GameState.DASH_ICE_RAM_DAMAGE, _dash_dir * GameState.DASH_RAM_KNOCKBACK, global_position)


## Скользишь по льду быстро и въехал в мышь - ей 1 урон и отброс (у каждой мыши своя пауза).
func _ice_slide_ram() -> void:
	var now := Time.get_ticks_msec()
	if velocity.length() < GameState.PLAYER_ICE_RAM_SPEED:
		return
	for enemy: Node2D in Combat.enemies():
		if now < int(_ram_cd.get(enemy.get_instance_id(), 0)):
			continue
		if enemy.global_position.distance_to(global_position) < GameState.DASH_RAM_RADIUS + Combat.radius_of(enemy) - 6.0:
			_ram_cd[enemy.get_instance_id()] = now + 500
			enemy.take_damage(GameState.PLAYER_ICE_RAM_DAMAGE, velocity.normalized() * GameState.DASH_RAM_KNOCKBACK, global_position)


## Полупрозрачный «след» рывка: копия текущего кадра, которая тает за 0.2 с.
func _spawn_ghost() -> void:
	var tex := sprite.current_texture()
	if tex == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = tex
	ghost.offset = sprite.offset
	ghost.flip_h = sprite.flip_h
	ghost.global_position = global_position
	ghost.modulate = Color(0.75, 0.95, 1.0, 0.55) if not _dash_on_ice else Color(0.56, 0.88, 1.0, 0.7)
	get_parent().add_child(ghost)
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.2)
	tween.tween_callback(ghost.queue_free)


# ---------------------------------------------------------------- анимация и шаги
func _play_locked(anim: String, time: float) -> void:
	_anim_lock = time
	sprite.play_dir(anim, _aim)


func _update_anim(input: Vector2, repairing: bool) -> void:
	if _anim_lock > 0.0:
		return
	if repairing:
		sprite.play_dir("repair")
	elif input != Vector2.ZERO:
		sprite.play_dir("walk", _aim)
	else:
		sprite.play_dir("idle", _aim)


func _footsteps(delta: float, level: Level, input: Vector2) -> void:
	if input == Vector2.ZERO or level == null:
		_step_timer = 0.0
		return
	_step_timer -= delta
	if _step_timer > 0.0:
		return
	_step_timer = 0.3
	match level.snow.state_at(global_position):
		SnowGrid.Cell.SNOW1:
			Sfx.play("sfx_step_snow", 0.1, -8.0)
		SnowGrid.Cell.SNOW2, SnowGrid.Cell.DRIFT:
			Sfx.play("sfx_step_snow_deep", 0.1, -8.0)
		SnowGrid.Cell.WATER:
			Sfx.play("sfx_step_water", 0.1, -8.0)
		SnowGrid.Cell.ICE:
			pass
		_:
			Sfx.play("sfx_step_wood", 0.1, -10.0)
