class_name Fireplace
extends Node2D
## Камин: E - спичка раз в час, C - карагандинский уголь (тает весь снег).
## footprint - клетки коллизии вокруг узла.

const CELL := 16

@export var footprint := Vector2i.ZERO

@onready var sprite: Sprite2D = $Sprite2D
@onready var sparks: CPUParticles2D = $Sparks


func _ready() -> void:
	add_to_group("interactables")
	add_to_group("fireplace")
	if footprint != Vector2i.ZERO:
		add_to_group("solid_furniture")


func footprint_cells() -> Array[Vector2i]:
	var level := get_parent()
	while level != null and not (level is Level):
		level = level.get_parent()
	var p := ((level as Node2D).to_local(global_position) if level else global_position) / CELL
	var x0 := roundi(p.x - footprint.x * 0.5)
	var y0 := roundi(p.y - footprint.y * 0.5)
	var cells: Array[Vector2i] = []
	for x in range(x0, x0 + footprint.x):
		for y in range(y0, y0 + footprint.y):
			cells.append(Vector2i(x, y))
	return cells


func has_match() -> bool:
	return GameState.fireplace_hour != GameState.wave_index


func can_interact(player: Node2D) -> bool:
	var wm := get_tree().get_first_node_in_group("wave_manager") as WaveManager
	if wm == null or not (wm.state in [WaveManager.State.WAVE, WaveManager.State.BREAK, WaveManager.State.BOSS]):
		return false
	return player.global_position.distance_to(global_position) < GameState.FIREPLACE_DISTANCE


func interact_hint() -> String:
	var text := tr("E: взять спичку из камина") if has_match() else tr("Спичку из камина уже взял, следующая через час")
	if GameState.coal > 0:
		text = tr("C: бросить карагандинский уголь в камин") + "\n" + text
	return text


func interact(_player: Node2D) -> void:
	if not has_match():
		Sfx.play("sfx_ui_deny")
		GameState.say("Камин даёт одну спичку в час")
		return
	GameState.fireplace_hour = GameState.wave_index
	GameState.add_matches(GameState.FIREPLACE_MATCHES)
	GameState.say("+1 спичка из камина")
	Sfx.play_at("sfx_match_strike", global_position)
	Fx.burst(global_position, [Color("fff3b0"), Color("f28b30")], 10, 50.0)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("use_coal") or GameState.coal <= 0:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or player.dead or player.input_locked:
		return
	get_viewport().set_input_as_handled()
	if not can_interact(player):
		Sfx.play("sfx_ui_deny")
		GameState.say("Уголь горит только в камине, подойди к нему")
		return
	burn_coal()


## Пасхалка: печь на карагандинском угле растапливает весь снег на карте.
func burn_coal() -> void:
	GameState.coal -= 1
	GameState.inventory_changed.emit()
	GameState.say("Карагандинский уголь! Печь жарит так, что снег тает по всей комнате")
	Sfx.play_at("sfx_coal_roar", global_position)
	Fx.shake(5.0, 0.6)
	for i in 3:
		Fx.burst(global_position + Vector2(randf_range(-12, 12), randf_range(-10, 4)),
			[Color("fff3b0"), Color("f28b30"), Color("d7192e")], 18, 90.0)
	var level := get_tree().get_first_node_in_group("level") as Level
	if level:
		level.snow.melt_all(GameState.COAL_MELT_TIME)


func _process(_delta: float) -> void:
	var lit := has_match()
	if sprite.hframes > 1:
		sprite.frame = int(Time.get_ticks_msec() / 150) % sprite.hframes
	sprite.self_modulate = Color(1.2, 1.1, 0.95) if lit else Color(0.7, 0.7, 0.8)
	sparks.emitting = lit
