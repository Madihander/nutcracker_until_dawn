class_name Tutorial
extends Node
## Обучение: подсказки по шагам в первый час, в перерыве, после покупки ствола и при атаке на шкаф.

const STEPS: Array[Dictionary] = [
	{"id": "goal", "text": "Цель: не подпусти мышей к шкафу с игрушками. Его прочность в полоске наверху. Продержись до рассвета!", "min": 6.0, "max": 8.0},
	{"id": "move", "text": "WASD: идти, мышь: целиться, ЛКМ: удар саблей.", "min": 3.0, "max": 14.0, "until": "move_attack"},
	{"id": "dash", "text": "Shift или Пробел: рывок сквозь мышей.", "min": 2.5, "max": 10.0, "until": "dash"},
	{"id": "snow", "text": "Снег копится и замедляет, а через высокий сугроб не пройти. F: бросить спичку, снег растает в воду.", "min": 3.0, "max": 14.0, "until": "use_match"},
	{"id": "ice", "text": "Вода через 20 секунд замёрзнет в лёд. На льду скользко, а рывок по льду сбивает мышей.", "min": 7.0, "max": 8.0},
]
const SHOP_STEP := {"id": "shop", "text": "Перерыв! Беги к часам Дроссельмейера в левом верхнем углу и нажми E, там магазин. Enter: в бой раньше.", "min": 3.0, "max": 40.0, "until": "shop"}
const GUN_STEP := {"id": "gun", "text": "Ствол куплен! 2: ствол, 1: сабля. Снежки кончились? R у снега.", "min": 6.0, "max": 8.0}
const REPAIR_STEP := {"id": "repair", "text": "Шкаф грызут! Встань рядом и держи E, чтобы починить.", "min": 5.0, "max": 7.0}
const REPAIR_AT := 0.8  ## доля прочности шкафа, после которой подсказать про починку

var _queue: Array[Dictionary] = []
var _step: Dictionary = {}
var _time := 0.0
var _moved := 0.0
var _attacked := false
var _last_pos := Vector2.INF
var _wave_manager: WaveManager
var _shop_opened := false


func _ready() -> void:
	_connect.call_deferred()


func _connect() -> void:
	_wave_manager = get_tree().get_first_node_in_group("wave_manager") as WaveManager
	if _wave_manager:
		_wave_manager.state_changed.connect(_on_state)
		_on_state(_wave_manager.state)
	var cabinet := get_tree().get_first_node_in_group("cabinet") as Cabinet
	if cabinet:
		cabinet.hp_changed.connect(_on_cabinet_hp)
	GameState.inventory_changed.connect(_on_inventory)
	var shop := get_tree().get_first_node_in_group("shop_ui") as CanvasLayer
	if shop:
		# ловим сам факт открытия: магазин могли открыть и закрыть между кадрами шага
		shop.visibility_changed.connect(func() -> void: _shop_opened = _shop_opened or shop.visible)


func _on_state(state: WaveManager.State) -> void:
	match state:
		WaveManager.State.WAVE:
			if GameState.wave_index == 0:
				for s in STEPS:
					_push(s)
		WaveManager.State.BREAK:
			_drop_wave_steps()
			_push(SHOP_STEP, true)
		WaveManager.State.BOSS, WaveManager.State.DAWN, WaveManager.State.DEFEAT:
			_queue.clear()
			_finish()


func _on_cabinet_hp(hp: float, max_hp: float) -> void:
	if max_hp > 0.0 and hp < max_hp * REPAIR_AT and _wave_manager and _wave_manager.state == WaveManager.State.WAVE:
		_push(REPAIR_STEP, true)


func _on_inventory() -> void:
	if GameState.gun_id != "":
		_push(GUN_STEP, true)


func _push(step: Dictionary, urgent: bool = false) -> void:
	var id: String = step.id
	if GameState.tutorial_seen.has(id) or _step.get("id", "") == id:
		return
	for q in _queue:
		if q.id == id:
			return
	if urgent:
		_queue.push_front(step)
		if not _step.is_empty() and _step.get("id", "") in ["goal", "move", "dash", "snow", "ice"]:
			_queue.insert(1, _step)  # шаг первого часа вернётся после срочного
			_step = {}
	else:
		_queue.append(step)


func _drop_wave_steps() -> void:
	_queue = _queue.filter(func(q: Dictionary) -> bool: return not q.id in ["goal", "move", "dash", "snow", "ice"])
	if _step.get("id", "") in ["goal", "move", "dash", "snow", "ice"]:
		_step = {}
		GameState.tutorial_hint.emit("")


func _process(delta: float) -> void:
	_track_input()
	if _step.is_empty():
		if _queue.is_empty():
			return
		_step = _queue.pop_front()
		_time = 0.0
		_moved = 0.0
		_attacked = false
		_shop_opened = false
		GameState.tutorial_seen[_step.id] = true
		GameState.tutorial_hint.emit(tr(_step.text))
		return
	_time += delta
	if _time >= float(_step.max) or (_time >= float(_step.min) and _done(str(_step.get("until", "")))):
		_finish()


func _finish() -> void:
	_step = {}
	GameState.tutorial_hint.emit("")


func _done(until: String) -> bool:
	match until:
		"move_attack":
			return _moved > 40.0 and _attacked
		"dash", "use_match":
			return _step.get("pressed", false)
		"shop":
			return _shop_opened
		"":
			return false
	return false


func _track_input() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player:
		if _last_pos != Vector2.INF:
			_moved += player.global_position.distance_to(_last_pos)
		_last_pos = player.global_position
	if Input.is_action_just_pressed("attack"):
		_attacked = true
	var until := str(_step.get("until", ""))
	if until != "" and InputMap.has_action(until) and Input.is_action_just_pressed(until):
		_step.pressed = true
