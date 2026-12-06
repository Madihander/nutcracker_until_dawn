class_name WaveManager
extends Node
## Цикл ночи: пролог → волны с перерывами → король → рассвет. Поражение - повтор часа.

signal state_changed(state: State)
signal message(text: String, duration: float)
signal boss_spawned(boss: MouseKing)

enum State { PROLOGUE, WAVE, BREAK, BOSS, DAWN, DEFEAT }

const PROLOGUE := preload("res://resources/dialogue/prologue.gd")
const BOSS_INTRO := preload("res://resources/dialogue/boss_intro.gd")
const VICTORY := preload("res://resources/dialogue/victory.gd")
const SLIPPER_SCENE := preload("res://scenes/pickups/slipper.tscn")
const KRAKATUK_SCENE := preload("res://scenes/pickups/krakatuk.tscn")
const MUSIC := {State.PROLOGUE: "music_menu", State.WAVE: "music_battle", State.BREAK: "music_shop",
	State.BOSS: "music_boss", State.DAWN: "music_dawn", State.DEFEAT: ""}

@export var mouse_scene: PackedScene
@export var rifleman_scene: PackedScene
@export var brute_scene: PackedScene
@export var boss_scene: PackedScene

var state: State = State.PROLOGUE
var break_time_left := 0.0
var boss: MouseKing
var dawn_bonus: Array = []  ## бонусы рассвета [[название, очки], …] для экрана «Рассвет»

var _queue: Array[PackedScene] = []
var _spawn_timer := 0.0
var _snow_timer := 0.0
var _slipper_timer := -1.0
var _countdown_tick := 0
var _level: Level
var _cabinet: Cabinet
var _player: Player
var _dialogue: DialogueBox


func _ready() -> void:
	add_to_group("wave_manager")
	GameState.player_died.connect(_on_defeat.bind("Щелкунчик сломан", "Деревянный солдат больше не может держать саблю."))
	_start_run.call_deferred()


func enemies_left() -> int:
	return _queue.size() + get_tree().get_nodes_in_group("enemies").size()


func _start_run() -> void:
	_level = get_tree().get_first_node_in_group("level")
	_cabinet = get_tree().get_first_node_in_group("cabinet")
	_player = get_tree().get_first_node_in_group("player")
	_dialogue = get_tree().get_first_node_in_group("dialogue_box")
	_cabinet.destroyed.connect(_on_defeat.bind("Мыши унесли игрушки", "Шкаф разгрызен, и мышиное войско тащит игрушки под диван."))
	if _dialogue:
		_dialogue.event.connect(_on_dialogue_event)
	GameState.reset_run()
	if GameState.start_wave >= 0:
		GameState.wave_index = GameState.start_wave
		_start_wave(GameState.start_wave)
		return
	_set_state(State.PROLOGUE)
	if not GameState.prologue_seen and _dialogue:
		GameState.prologue_seen = true
		_dialogue.play(PROLOGUE.LINES)
		await _dialogue.finished
	else:
		_on_dialogue_event("window_breaks")
	_start_wave(0)


## fresh = false - повтор часа после поражения (спичка за час не выдаётся второй раз).
func _start_wave(index: int, fresh: bool = true) -> void:
	GameState.wave_index = index
	var data := GameState.current_wave()
	if fresh and index > 0:
		GameState.add_matches(GameState.MATCHES_PER_WAVE)
	GameState.save_checkpoint({"cabinet_hp": _cabinet.hp, "snow": _level.snow.snapshot()})
	_snow_timer = GameState.SNOW_TICK
	_slipper_timer = randf_range(GameState.SLIPPER_SPAWN_DELAY.x, GameState.SLIPPER_SPAWN_DELAY.y)
	var hour := int(data.hour)
	if data.get("boss", false):
		_queue.clear()
		if boss_scene == null:
			_dawn()
			return
		_set_state(State.BOSS)
		_spawn_boss()
		if _dialogue and fresh:
			_dialogue.play(BOSS_INTRO.LINES)
		else:
			Sfx.chime(hour)
		message.emit(tr("%02d:00. Мышиный король!") % hour, 2.5)
		return
	_queue.clear()
	for i in int(data.mice):
		_queue.append(mouse_scene)
	for i in int(data.get("riflemen", 0)):
		_queue.append(rifleman_scene if rifleman_scene else mouse_scene)
	for i in int(data.get("brutes", 0)):
		_queue.append(brute_scene if brute_scene else mouse_scene)
	_queue.shuffle()
	_spawn_timer = 1.5
	_set_state(State.WAVE)
	Sfx.chime(12 if hour == 0 else hour)
	message.emit(tr("%02d:00, волна %d из %d") % [hour, index + 1, GameState.boss_wave_index()], 2.0)


func _process(delta: float) -> void:
	match state:
		State.WAVE, State.BOSS:
			GameState.stats.time = float(GameState.stats.get("time", 0.0)) + delta
			_tick_wave(delta)
		State.BREAK:
			_tick_snow(delta, GameState.SNOW_BREAK_SHARE)
			break_time_left -= delta
			if break_time_left <= 5.0 and ceili(break_time_left) != _countdown_tick:
				_countdown_tick = ceili(break_time_left)
				Sfx.play("sfx_break_countdown")
			if break_time_left <= 0.0 or Input.is_action_just_pressed("skip_break"):
				_start_wave(GameState.wave_index + 1)
	if OS.is_debug_build():
		_debug_keys()


func _tick_wave(delta: float) -> void:
	_tick_snow(delta, 1.0)
	if _slipper_timer > 0.0:
		_slipper_timer -= delta
		if _slipper_timer <= 0.0:
			_spawn_slipper()
	if state == State.BOSS:
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0 and not _queue.is_empty():
		_spawn_timer = GameState.SPAWN_INTERVAL
		_spawn_group()
	if enemies_left() == 0:
		_finish_wave()


## Снег идёт всю ночь: в волне - по таблице, в перерыве - слабее (share).
func _tick_snow(delta: float, share: float) -> void:
	_snow_timer -= delta
	if _snow_timer > 0.0:
		return
	_snow_timer = GameState.SNOW_TICK
	var count := roundi(int(GameState.current_wave().snow) * share)
	if count > 0:
		_level.snow.add_snow(count)
		Sfx.play("sfx_snow_gust", 0.1, -6.0)


func _spawn_group() -> void:
	var points := _level.spawn_points()
	if points.is_empty():
		push_error("WaveManager: на уровне нет маркеров в группе mouse_spawn")
		return
	var alive := get_tree().get_nodes_in_group("enemies").size()
	var max_alive := int(GameState.current_wave().max_alive)
	var origin: Vector2 = points.pick_random()
	var group_size := randi_range(GameState.SPAWN_GROUP.x, GameState.SPAWN_GROUP.y)
	var spawned := false
	for i in group_size:
		if _queue.is_empty() or alive >= max_alive:
			break
		var enemy := _queue.pop_back().instantiate() as Node2D
		enemy.global_position = origin + Vector2(randf_range(-10, 10), randf_range(-10, 10))
		_level.entities.add_child(enemy)
		alive += 1
		spawned = true
	if spawned:
		Sfx.play_at("sfx_mouse_spawn", origin, 0.1)
		Fx.strip("res://assets/fx/fx_spawn_dust.png", origin, 32.0)


func _spawn_slipper() -> void:
	var slipper := SLIPPER_SCENE.instantiate() as Node2D
	slipper.global_position = _level.random_open_point(_player.global_position, 96.0)
	_level.entities.add_child(slipper)


func _spawn_boss() -> void:
	boss = boss_scene.instantiate() as MouseKing
	var points := _level.spawn_points()
	boss.global_position = points[0] if not points.is_empty() else _level.player_start.global_position + Vector2(300, 0)
	_level.entities.add_child(boss)
	boss.defeated.connect(_on_boss_defeated)
	boss_spawned.emit(boss)


func _finish_wave() -> void:
	Sfx.play("sfx_wave_clear")
	if GameState.wave_index + 1 >= GameState.wave_count():
		_dawn()
		return
	GameState.toast.emit(tr("Час отбит: +%d очков") % GameState.score_hour(_cabinet.hp))
	break_time_left = GameState.BREAK_DURATION
	_countdown_tick = 0
	_set_state(State.BREAK)
	message.emit(tr("Час отбит! Перерыв %d с: часы Дроссельмейера открыты. Enter: в бой раньше.") % int(GameState.BREAK_DURATION), 3.5)


func _on_boss_defeated(at: Vector2) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		e.take_damage(999, Vector2.ZERO)
	_queue.clear()
	if _dialogue:
		_dialogue.play(VICTORY.LINES)
		await _dialogue.finished
	var nut := KRAKATUK_SCENE.instantiate() as Node2D
	nut.global_position = at
	_level.entities.add_child.call_deferred(nut)
	nut.picked.connect(_dawn)
	message.emit(tr("Подбери орех Кракатук!"), 4.0)


func _dawn() -> void:
	if state == State.DAWN:
		return
	_set_state(State.DAWN)
	dawn_bonus = GameState.score_dawn(_cabinet.hp)
	Sfx.stop_loops()
	Sfx.play("sfx_dawn")
	message.emit(tr("Рассвет! Снег тает…"), 3.0)
	await _level.snow.melt_all(2.5)
	await get_tree().create_timer(0.8).timeout
	var end := get_tree().get_first_node_in_group("end_screen")
	if end:
		end.show_dawn()


func _on_defeat(title: String, subtitle: String) -> void:
	if state == State.DEFEAT or state == State.DAWN:
		return
	_set_state(State.DEFEAT)
	Sfx.stop_loops()
	Sfx.play("sfx_defeat")
	await get_tree().create_timer(1.2).timeout
	var end := get_tree().get_first_node_in_group("end_screen")
	if end:
		end.show_defeat(title, subtitle)
	else:
		retry_hour()


## Начать текущий час заново с чекпоинта (кнопка «Повторить час» и пауза).
func retry_hour() -> void:
	get_tree().paused = false
	for n in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("pickups") \
			+ get_tree().get_nodes_in_group("boss") + get_tree().get_nodes_in_group("mines"):
		n.queue_free()
	for p in get_tree().get_nodes_in_group("projectiles"):
		p.queue_free()
	boss = null
	GameState.retries += 1
	var extra := GameState.load_checkpoint()
	_cabinet.set_hp(extra.get("cabinet_hp", GameState.CABINET_HP))
	_level.snow.restore(extra.get("snow", {}))
	_player.respawn(_level.player_start.global_position)
	await get_tree().process_frame  # дать queue_free отработать до подсчёта врагов
	_start_wave(GameState.wave_index, false)


func _on_dialogue_event(event_name: String) -> void:
	match event_name:
		"clock_chime":
			Sfx.chime(12 if GameState.wave_index == 0 else int(GameState.current_wave().hour))
		"window_breaks":
			Fx.shake(5.0, 0.4)
			if _level:
				_level.snow.add_snow(GameState.START_SNOW)  # окно разбито - первые заносы
		"shop_glow":
			Sfx.play("sfx_shop_open", 0.0, -6.0)


func _set_state(s: State) -> void:
	state = s
	Sfx.music(MUSIC.get(s, ""))
	state_changed.emit(s)


func _debug_keys() -> void:
	if Input.is_action_just_pressed("debug_kill_all"):
		_queue.clear()
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.has_method("chop_head"):
				e.chop_head()  # королю - по голове за нажатие
			elif e.has_method("take_damage"):
				e.take_damage(999, Vector2.ZERO)
	if Input.is_action_just_pressed("debug_melt"):
		_level.snow.melt(_level.get_global_mouse_position())
	if Input.is_action_just_pressed("debug_snow"):
		_level.snow.add_snow(40)
	if Input.is_action_just_pressed("debug_nuts"):
		GameState.add_nuts(100)
	if Input.is_action_just_pressed("debug_next_hour") and state != State.DAWN:
		_queue.clear()
		for e in get_tree().get_nodes_in_group("enemies"):
			e.queue_free()
		_start_wave(mini(GameState.wave_index + 1, GameState.boss_wave_index()))
