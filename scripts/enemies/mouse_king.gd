class_name MouseKing
extends CharacterBody2D
## Мышиный король: 7 голов по 15 HP, рывок, призыв мышей, таран (4–2 головы), ярость (1 голова).
## После льда врезался в стену - оглушён 2 с, урон ×2.

signal heads_changed(alive: int, current_hp: int)
signal defeated(at: Vector2)

enum S { WALK, WINDUP, CHARGE, STUNNED, DEAD, DASH_WINDUP, DASH }

const MOUSE_SCENE := preload("res://scenes/enemies/mouse.tscn")
const BRUTE_SCENE := preload("res://scenes/enemies/brute.tscn")
const PROJECTILE := preload("res://scenes/weapons/projectile.tscn")
const ANIMS := {
	"idle": [4.0, true],
	"walk": [10.0, true],
	"charge": [14.0, true],
	"stunned": [6.0, true],
	"summon": [8.0, false],
	"death": [8.0, false],
}
const FALLBACK := {"charge": "walk", "stunned": "idle", "summon": "idle"}
## Где над телом «сидят» головы (веер), в пикселях от ног. Нужно, чтобы понять,
## по какой голове пришёлся удар, и откуда падает корона.
const HEAD_FAN_CENTER := Vector2(0, -44)
const HEAD_FAN_RADIUS := 22.0
const CABINET_BITE_DISTANCE := 10.0
const REPATH_TIME := 0.6

@export var hit_radius := 16.0

var heads: Array[int] = []
var state := S.WALK

var _t := 0.0
var _summon_cd := 4.0
var _charge_cd := GameState.KING_CHARGE_INTERVAL
var _fan_cd := GameState.KING_FAN_INTERVAL
var _dash_cd := 2.0
var _dash_dir := Vector2.RIGHT
var _burn_acc := 0.0
var _hunting := false
var _touch_cd := 0.0
var _charge_dir := Vector2.RIGHT
var _charge_on_ice := false
var _knock := Vector2.ZERO
var _path := PackedVector2Array()
var _path_i := 0
var _repath := 0.0
var _facing := Vector2.LEFT

@onready var sprite: DirSprite = $Sprite


func _ready() -> void:
	add_to_group("boss")
	add_to_group("enemies")
	add_to_group("actors")
	heads.resize(GameState.KING_HEADS)
	heads.fill(GameState.KING_HEAD_HP)
	sprite.setup("res://assets/sprites/king/king_", ANIMS, FALLBACK)


func alive_heads() -> int:
	return heads.size() - heads.count(0)


func current_head_hp() -> int:
	for hp in heads:
		if hp > 0:
			return hp
	return 0


func phase() -> int:
	var n := alive_heads()
	if n <= 1:
		return 3
	if n <= GameState.KING_CHARGE_FROM_HEADS:
		return 2
	return 1


func _physics_process(delta: float) -> void:
	if state == S.DEAD:
		return
	_t -= delta
	_touch_cd -= delta
	_repath -= delta
	var level := get_tree().get_first_node_in_group("level") as Level
	var player := get_tree().get_first_node_in_group("player") as Player
	match state:
		S.WALK:
			_walk(delta, level, player)
		S.WINDUP:
			sprite.offset.x = randf_range(-1.5, 1.5)
			if player:
				_facing = player.global_position - global_position
			sprite.play_dir("charge", _facing)
			if _t <= 0.0:
				sprite.offset.x = 0.0
				_charge_dir = _facing.normalized()
				_charge_on_ice = false
				state = S.CHARGE
				_t = GameState.KING_CHARGE_TIME
				Sfx.play("sfx_king_charge")
		S.CHARGE:
			_charge(level)
		S.DASH_WINDUP:
			sprite.offset.x = randf_range(-1.0, 1.0)
			if player:
				_facing = player.global_position - global_position
			sprite.play_dir("charge", _facing)
			if _t <= 0.0:
				sprite.offset.x = 0.0
				_dash_dir = _facing.normalized()
				_charge_on_ice = false
				state = S.DASH
				_t = GameState.KING_DASH_TIME
				Sfx.play("sfx_player_dash", 0.05, 0.0, 0.0, 0.7)
		S.DASH:
			_dash(level)
		S.STUNNED:
			sprite.play_dir("stunned")
			sprite.rotation = sin(_t * 18.0) * 0.06
			if _t <= 0.0:
				sprite.rotation = 0.0
				sprite.self_modulate = Color.WHITE
				state = S.WALK
	_touch_player(player)


func _walk(delta: float, level: Level, player: Player) -> void:
	var cabinet := get_tree().get_first_node_in_group("cabinet") as Cabinet
	var dir := Vector2.ZERO
	var to_player := INF
	if player and not player.dead:
		to_player = global_position.distance_to(player.global_position)
	# поводок с запасом, чтобы король не дёргался на границе
	var leash := GameState.KING_LEASH * (1.15 if _hunting else 1.0)
	var was_hunting := _hunting
	_hunting = to_player < leash
	if was_hunting and not _hunting:
		GameState.say("Король повернул к шкафу!")
	if _hunting:
		if to_player > hit_radius + 4.0:
			dir = _follow_path(level, player.global_position) if to_player > 48.0 \
				else global_position.direction_to(player.global_position)
		_facing = player.global_position - global_position
	elif cabinet:
		if cabinet.distance_to(global_position) < CABINET_BITE_DISTANCE + hit_radius * 0.5:
			cabinet.damage(GameState.KING_BITE_CABINET_PER_SEC * delta)
			Sfx.play_at("sfx_mouse_gnaw", global_position, 0.05, 0.4)
			_facing = cabinet.global_position - global_position
		else:
			dir = _follow_path(level, cabinet.global_position)
	var speed := GameState.KING_SPEED * (GameState.KING_RAGE_SPEED_MULT if phase() == 3 else 1.0)
	if level:
		speed *= maxf(level.snow.speed_mult_at(global_position), 0.55)
	velocity = dir * speed + _knock
	_knock = _knock.move_toward(Vector2.ZERO, 400.0 * delta)
	move_and_slide()
	if dir != Vector2.ZERO:
		_facing = dir
	sprite.play_dir("walk" if dir != Vector2.ZERO else "idle", _facing)

	_summon_cd -= delta
	if _summon_cd <= 0.0:
		_summon_cd = GameState.KING_SUMMON_INTERVAL
		_summon(level)
	if phase() >= 2 and player and not player.dead:
		_charge_cd -= delta
		if _charge_cd <= 0.0 and to_player < 280.0:
			_charge_cd = GameState.KING_CHARGE_INTERVAL
			state = S.WINDUP
			_t = GameState.KING_CHARGE_WINDUP
			sprite.self_modulate = Color(1.6, 0.7, 0.7)
			create_tween().tween_property(sprite, "self_modulate", Color.WHITE, GameState.KING_CHARGE_WINDUP)
			return
	_dash_cd -= delta
	if _hunting and _dash_cd <= 0.0 and to_player > GameState.KING_DASH_RANGE.x and to_player < GameState.KING_DASH_RANGE.y:
		_dash_cd = GameState.KING_DASH_COOLDOWN
		state = S.DASH_WINDUP
		_t = GameState.KING_DASH_WINDUP
		sprite.self_modulate = Color(1.5, 1.3, 0.7)
		create_tween().tween_property(sprite, "self_modulate", Color.WHITE, GameState.KING_DASH_WINDUP)
		return
	if phase() == 3 and player and not player.dead:
		_fan_cd -= delta
		if _fan_cd <= 0.0:
			_fan_cd = GameState.KING_FAN_INTERVAL
			_seed_fan(player.global_position)


func _charge(level: Level) -> void:
	var on_ice := level != null and level.snow.is_ice_at(global_position)
	_charge_on_ice = _charge_on_ice or on_ice
	velocity = _charge_dir * GameState.KING_CHARGE_SPEED
	move_and_slide()
	sprite.play_dir("charge", _charge_dir)
	if get_slide_collision_count() > 0:
		if _charge_on_ice:
			_stun()
		else:
			Fx.shake(3.0, 0.15)
			state = S.WALK
		return
	# по льду таран не кончается сам - только об стену
	if _t <= 0.0 and not on_ice:
		state = S.WALK


## Рывок как у Щелкунчика: быстрый и короткий. По льду не кончается до стены.
func _dash(level: Level) -> void:
	var on_ice := level != null and level.snow.is_ice_at(global_position)
	_charge_on_ice = _charge_on_ice or on_ice
	velocity = _dash_dir * (GameState.KING_DASH_DISTANCE / GameState.KING_DASH_TIME)
	move_and_slide()
	sprite.play_dir("charge", _dash_dir)
	if get_slide_collision_count() > 0:
		if _charge_on_ice:
			_stun()
		else:
			state = S.WALK
		return
	if _t <= 0.0 and not on_ice:
		state = S.WALK


func _stun() -> void:
	state = S.STUNNED
	_t = GameState.KING_STUN_TIME
	sprite.self_modulate = Color(0.75, 0.9, 1.3)
	Fx.shake(7.0, 0.35)
	Fx.strip("res://assets/fx/fx_freeze.png", global_position + Vector2(0, -40), 48.0, 10.0)
	Sfx.play("sfx_king_stun")
	GameState.say("Король оглушён! Урон ×2")


func _touch_player(player: Player) -> void:
	if player == null or player.dead or _touch_cd > 0.0:
		return
	if player.global_position.distance_to(global_position) < hit_radius + 6.0:
		_touch_cd = 0.6
		player.hurt(GameState.KING_TOUCH_DAMAGE, global_position)


func _summon(level: Level) -> void:
	if level == null:
		return
	Sfx.play("sfx_king_summon")
	sprite.play_dir("summon")
	var night := GameState.night()
	var hunters := int(night.get("king_hunters", 0))
	var scenes: Array[PackedScene] = []
	for i in GameState.KING_SUMMON_COUNT:
		scenes.append(MOUSE_SCENE)
	if randf() < float(night.get("king_brute_chance", 0.0)):
		for i in GameState.KING_SUMMON_BRUTES:
			scenes.append(BRUTE_SCENE)
		GameState.say("Король призвал громил!")
	for i in scenes.size():
		var m := scenes[i].instantiate() as Mouse
		if m.brute:
			pass  # громилы ведут себя как обычно: к шкафу, но кусают Щелкунчика рядом
		elif i < hunters:
			m.hunter = true  # охотники гонятся за Щелкунчиком
			m.modulate = Color(1.25, 0.75, 0.75)
		else:
			m.cabinet_only = true  # остальная свита бежит грызть шкаф
			m.modulate = Color(1.0, 0.85, 1.15)
		var offset := Vector2.RIGHT.rotated(TAU * i / scenes.size()) * (hit_radius + 14.0)
		m.global_position = global_position + offset
		level.entities.add_child(m)
		Fx.strip("res://assets/fx/fx_spawn_dust.png", m.global_position, 24.0)


func _seed_fan(at: Vector2) -> void:
	var from := global_position
	var base := from.direction_to(at)
	var n := GameState.KING_FAN_SEEDS
	for i in n:
		var a := deg_to_rad(lerpf(-GameState.KING_FAN_ANGLE * 0.5, GameState.KING_FAN_ANGLE * 0.5, float(i) / (n - 1)))
		var p := PROJECTILE.instantiate() as Projectile
		p.setup_enemy(base.rotated(a), GameState.SEED_SPEED * 1.2, GameState.SEED_DAMAGE)
		p.global_position = from
		p.height = 24.0
		get_parent().add_child(p)
	Sfx.play("sfx_rifleman_shoot", 0.1, 0.0, 0.0, 0.7)


# ---------------------------------------------------------------- урон
func take_damage(amount: int, knockback: Vector2 = Vector2.ZERO, hit_pos: Vector2 = Vector2.INF) -> void:
	if state == S.DEAD:
		return
	if state == S.STUNNED:
		amount *= GameState.KING_STUN_DAMAGE_MULT
	var i := _head_for(hit_pos)
	if i < 0:
		return
	heads[i] = maxi(heads[i] - amount, 0)
	_knock = knockback * 0.15
	sprite.modulate = Color(3, 3, 3)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.1)
	Sfx.play("sfx_mouse_hurt", 0.1, 0.0, 0.05, 0.6)
	if heads[i] == 0:
		_head_lost(i)
	heads_changed.emit(alive_heads(), current_head_hp())


## Туфелька Мари: снимает голову целиком.
func chop_head() -> void:
	if state == S.DEAD:
		return
	var i := _head_for(Vector2.INF)
	if i >= 0:
		heads[i] = 0
		_head_lost(i)
		heads_changed.emit(alive_heads(), current_head_hp())


## Огонь спички: копим дробный урон, раз в целую единицу - по голове.
func burn(amount: float) -> void:
	_burn_acc += amount
	if _burn_acc >= 1.0:
		var n := int(_burn_acc)
		_burn_acc -= n
		take_damage(n)


## Попадание снегом короля не замедляет, но метод нужен - его зовут снаряды.
func apply_slow(_time: float = 0.0) -> void:
	pass


func head_position(i: int) -> Vector2:
	var a := deg_to_rad(lerpf(-70.0, 70.0, float(i) / (GameState.KING_HEADS - 1)))
	return global_position + HEAD_FAN_CENTER + Vector2(sin(a), -cos(a)) * HEAD_FAN_RADIUS * Vector2(1.0, 0.4)


func _head_for(hit_pos: Vector2) -> int:
	var best := -1
	var best_d := INF
	for i in heads.size():
		if heads[i] <= 0:
			continue
		if hit_pos == Vector2.INF:
			return i
		var d := absf(head_position(i).x - hit_pos.x)
		if d < best_d:
			best_d = d
			best = i
	return best


func _head_lost(i: int) -> void:
	Sfx.play("sfx_king_head_off")
	Fx.shake(5.0, 0.25)
	Fx.hitstop(0.08)
	_drop_crown(head_position(i))
	GameState.add_score(GameState.SCORE_KING_HEAD, head_position(i))
	var n := alive_heads()
	if n == 0:
		_die()
	elif n == GameState.KING_CHARGE_FROM_HEADS:
		GameState.say("Король в бешенстве: берегись тарана!")
	elif n == 1:
		Sfx.play("sfx_king_rage")
		GameState.say("Последняя голова! Ярость!")
		sprite.self_modulate = Color(1.3, 0.8, 0.8)


func _drop_crown(from: Vector2) -> void:
	var crown := Sprite2D.new()
	crown.texture = load("res://assets/sprites/items/crown.png")
	crown.global_position = from
	crown.z_index = 3
	get_parent().add_child(crown)
	var land := global_position + Vector2(randf_range(-30, 30), randf_range(6, 20))
	var tween := crown.create_tween().set_parallel()
	tween.tween_property(crown, "global_position:x", land.x, 0.5)
	tween.tween_property(crown, "global_position:y", land.y, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_property(crown, "rotation", randf_range(-3.0, 3.0), 0.5)
	tween.chain().tween_callback(func() -> void: crown.z_index = 0)


func _follow_path(level: Level, target: Vector2) -> Vector2:
	if level == null:
		return global_position.direction_to(target)
	if _repath <= 0.0 or _path_i >= _path.size():
		_repath = REPATH_TIME
		_path = level.find_path(global_position, target)
		_path_i = 1 if _path.size() > 1 else 0
	while _path_i < _path.size() and global_position.distance_to(_path[_path_i]) < 6.0:
		_path_i += 1
	if _path_i >= _path.size():
		return global_position.direction_to(target)
	return global_position.direction_to(_path[_path_i])


func _die() -> void:
	state = S.DEAD
	remove_from_group("enemies")
	remove_from_group("actors")
	collision_layer = 0
	collision_mask = 0
	GameState.add_kill("king", global_position + Vector2(0, -24))
	Sfx.play("sfx_king_death")
	Fx.burst(global_position + Vector2(0, -24), [Color("5a1f3a"), Color("ffd23f"), Color("c9a46c")], 30, 140.0)
	Fx.shake(8.0, 0.5)
	if sprite.has_anim("death"):
		sprite.play_dir("death")
		await sprite.animation_finished
	else:
		await sprite.fake_death(0.8)
	defeated.emit(global_position)
	remove_from_group("boss")
	queue_free()
