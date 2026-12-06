@tool
class_name FitSprite
extends Sprite2D
## Мебель на карте: подгоняет картинку под площадь fit; solid - ставит стену на её клетки.
## Точка узла - середина переднего края.

const CELL := 16

@export var fit := Vector2.ZERO:
	set(v):
		fit = v
		_fit()
@export var anchor_bottom := true:
	set(v):
		anchor_bottom = v
		_fit()
## В мебель упираются игрок и мыши (стена на клетках площади).
@export var solid := false:
	set(v):
		solid = v
		queue_redraw()
## Площадь на полу в клетках 16×16. (0, 0) - взять из fit (fit / 16).
@export var footprint := Vector2i.ZERO:
	set(v):
		footprint = v
		queue_redraw()
## Круглая площадь (ёлка, замок): радиус в клетках. 0 - прямоугольник footprint.
@export var round_radius := 0.0:
	set(v):
		round_radius = v
		queue_redraw()


func _ready() -> void:
	if not texture_changed.is_connected(_fit):
		texture_changed.connect(_fit)
	_fit()
	if Engine.is_editor_hint():
		set_notify_transform(true)
	elif solid:
		add_to_group("solid_furniture")


func _fit() -> void:
	if texture == null or fit == Vector2.ZERO:
		return
	var frame := Vector2(texture.get_width() / float(hframes), texture.get_height() / float(vframes))
	if absf(frame.x - fit.x) < 0.5:
		scale = Vector2.ONE
	else:
		scale = fit / frame
	offset = Vector2(0, -frame.y * 0.5) if anchor_bottom else Vector2.ZERO
	queue_redraw()


## Клетки, на которых в игре будет стена. Считаются от точки узла в координатах уровня.
func footprint_cells() -> Array[Vector2i]:
	var p := _level_position() / CELL
	var cells: Array[Vector2i] = []
	if round_radius > 0.0:
		var center := Vector2i(floori(p.x - 0.5), floori(p.y - round_radius - 0.5))
		var r := ceili(round_radius)
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				if Vector2(x, y).length() <= round_radius:
					cells.append(center + Vector2i(x, y))
		return cells
	var size := footprint if footprint != Vector2i.ZERO else Vector2i(roundi(fit.x / CELL), roundi(fit.y / CELL))
	var x0 := roundi(p.x - size.x * 0.5)
	var y0 := roundi(p.y) - size.y
	for x in range(x0, x0 + size.x):
		for y in range(y0, y0 + size.y):
			cells.append(Vector2i(x, y))
	return cells


## Позиция узла относительно уровня (Level может стоять не в нуле).
func _level_position() -> Vector2:
	var n := get_parent()
	while n != null and not (n is Level):
		n = n.get_parent()
	return (n as Node2D).to_local(global_position) if n else global_position


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint() or not solid or scale.x == 0.0 or scale.y == 0.0:
		return
	# рисуем в пикселях уровня: снимаем масштаб спрайта
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0 / scale.x, 1.0 / scale.y))
	var origin := _level_position()
	for c in footprint_cells():
		var r := Rect2(Vector2(c) * CELL - origin, Vector2(CELL, CELL))
		draw_rect(r, Color(1, 0.25, 0.25, 0.15))
		draw_rect(r, Color(1, 0.25, 0.25, 0.55), false, 1.0)
