@tool
class_name Blocker
extends Node2D
## Невидимая стена: size - клетки от левого верхнего угла, в редакторе фиолетовая.

const CELL := 16

@export var size := Vector2i(1, 1):
	set(value):
		size = Vector2i(maxi(value.x, 1), maxi(value.y, 1))
		queue_redraw()


func _ready() -> void:
	if Engine.is_editor_hint():
		set_notify_transform(true)
	else:
		add_to_group("solid_furniture")


## Клетки стены - тот же интерфейс, что у FitSprite: их ставит Level._stamp_furniture().
func footprint_cells() -> Array[Vector2i]:
	var corner := Vector2i((_level_position() / CELL).round())
	var cells: Array[Vector2i] = []
	for x in size.x:
		for y in size.y:
			cells.append(corner + Vector2i(x, y))
	return cells


func _level_position() -> Vector2:
	var n := get_parent()
	while n != null and not (n is Level):
		n = n.get_parent()
	return (n as Node2D).to_local(global_position) if n else global_position


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var origin := _level_position()
	for c in footprint_cells():
		var r := Rect2(Vector2(c) * CELL - origin, Vector2(CELL, CELL))
		draw_rect(r, Color(0.6, 0.3, 1.0, 0.2))
		draw_rect(r, Color(0.6, 0.3, 1.0, 0.7), false, 1.0)
