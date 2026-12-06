class_name Level
extends Node2D
## Уровень: слои Floor / Snow / Walls, мебель, поиск пути мышей (AStarGrid2D).

@export var generate_test_layout := true
## Прямоугольники (в клетках), где снег не выпадает - Камин и т.п.
@export var no_snow_rects: Array[Rect2i] = []
## Стены внутри комнаты (площадь мебели) рисовать паркетом (строка 7 тайлсета - тот же паркет), а не обоями:
## мебель сверху - спрайтом. Стены по краю карты остаются обоями.
@export var furniture_floor := false

const WALL_ROW := 6
const FURNITURE_ROW := 7  ## та же стена, но выглядит как паркет (под спрайтом мебели)

var astar := AStarGrid2D.new()
var map_rect := Rect2i()

@onready var floor_layer: TileMapLayer = $Floor
@onready var walls: TileMapLayer = $Walls
@onready var snow: SnowGrid = $Snow
@onready var entities: Node2D = $Entities
@onready var player_start: Marker2D = $PlayerStart

## Эффекты и всплывающие надписи - поверх персонажей (создаётся сам, если нет узла FX).
var fx_layer: Node2D

var _no_snow_cells := {}  ## клетки под сервантом и т.п.
var _spawn_cells: Array[Vector2i] = []  ## входы мышей: вокруг них снег не ложится


func _ready() -> void:
	add_to_group("level")
	# персонажи в ¾: кто ниже на экране, тот рисуется поверх
	entities.y_sort_enabled = true
	fx_layer = get_node_or_null("FX")
	if fx_layer == null:
		fx_layer = Node2D.new()
		fx_layer.name = "FX"
		fx_layer.z_index = 6
		add_child(fx_layer)
	if generate_test_layout and walls.get_used_cells().is_empty():
		_build_test_layout()
	map_rect = floor_layer.get_used_rect()
	_stamp_furniture()
	if furniture_floor:
		_paint_furniture_floor()
	_build_astar()
	_mark_cabinet_cells()
	for p in spawn_points():
		_spawn_cells.append(world_to_cell(p))
	snow.level = self
	snow.cell_changed.connect(_on_snow_changed)
	_setup_camera_limits()


# ---------------------------------------------------------------- координаты
func world_to_cell(world_pos: Vector2) -> Vector2i:
	return floor_layer.local_to_map(floor_layer.to_local(world_pos))


func cell_to_world(cell: Vector2i) -> Vector2:
	return floor_layer.to_global(floor_layer.map_to_local(cell))


func is_wall(cell: Vector2i) -> bool:
	return walls.get_cell_source_id(cell) != -1


func is_snowable(cell: Vector2i) -> bool:
	if not map_rect.has_point(cell) or is_wall(cell) or _no_snow_cells.has(cell):
		return false
	for r in no_snow_rects:
		if r.has_point(cell):
			return false
	# у входов мышей чисто: иначе стая вязнет в сугробе на выходе и её легко добивать
	var clear := GameState.SPAWN_CLEAR_RADIUS * GameState.SPAWN_CLEAR_RADIUS
	for s in _spawn_cells:
		if (cell - s).length_squared() <= clear:
			return false
	return true


## Случайная проходимая клетка без снега-сугроба (для туфельки Мари и т.п.).
func random_open_point(min_dist_from: Vector2 = Vector2.INF, min_dist: float = 0.0) -> Vector2:
	for attempt in 60:
		var cell := Vector2i(randi_range(map_rect.position.x + 1, map_rect.end.x - 2), randi_range(map_rect.position.y + 1, map_rect.end.y - 2))
		if is_wall(cell) or snow.get_state(cell) == SnowGrid.Cell.DRIFT:
			continue
		var p := cell_to_world(cell)
		if min_dist_from != Vector2.INF and p.distance_to(min_dist_from) < min_dist:
			continue
		return p
	return player_start.global_position


func spawn_points() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for m: Node2D in get_tree().get_nodes_in_group("mouse_spawn"):
		result.append(m.global_position)
	return result


func snow_sources() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for m: Node2D in get_tree().get_nodes_in_group("snow_source"):
		result.append(world_to_cell(m.global_position))
	return result


# ---------------------------------------------------------------- пути
## Путь в мировых координатах. Если цель недостижима - до ближайшей точки.
func find_path(from_world: Vector2, to_world: Vector2) -> PackedVector2Array:
	var from := world_to_cell(from_world)
	var to := world_to_cell(to_world)
	var out := PackedVector2Array()
	if not astar.is_in_boundsv(from) or not astar.is_in_boundsv(to) or astar.is_point_solid(from):
		out.append(to_world)
		return out
	for id in astar.get_id_path(from, to, true):
		out.append(cell_to_world(id))
	return out


## Можно ли сделать клетку непроходимой и не отрезать ни один спавн от серванта.
func can_block(cell: Vector2i) -> bool:
	var cabinet := get_tree().get_first_node_in_group("cabinet") as Node2D
	if cabinet == null:
		return true
	var target := world_to_cell(cabinet.global_position)
	astar.set_point_solid(cell, true)
	var ok := true
	for p in spawn_points():
		if astar.get_id_path(world_to_cell(p), target).is_empty():
			ok = false
			break
	astar.set_point_solid(cell, is_wall(cell))
	return ok


## Стены под мебелью: каждая мебель (FitSprite с solid, камин) сама говорит, какие клетки
## занимает. Поэтому мебель двигают мышкой в редакторе, а коллизия едет за ней.
func _stamp_furniture() -> void:
	for node: Node in get_tree().get_nodes_in_group("solid_furniture"):
		if not is_ancestor_of(node):
			continue
		for cell: Vector2i in node.footprint_cells():
			walls.set_cell(cell, 0, Vector2i(absi(cell.x * 3 + cell.y * 5) % 4, FURNITURE_ROW))


func _paint_furniture_floor() -> void:
	for cell in walls.get_used_cells():
		var edge := cell.x <= map_rect.position.x or cell.x >= map_rect.end.x - 1 \
				or cell.y <= map_rect.position.y + 1 or cell.y >= map_rect.end.y - 1
		if not edge and walls.get_cell_atlas_coords(cell).y == WALL_ROW:
			walls.set_cell(cell, 0, Vector2i(absi(cell.x * 3 + cell.y * 5) % 4, FURNITURE_ROW))


func _build_astar() -> void:
	astar.region = map_rect
	astar.cell_size = Vector2(GameState.TILE, GameState.TILE)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for cell in walls.get_used_cells():
		if astar.is_in_boundsv(cell):
			astar.set_point_solid(cell, true)


func _on_snow_changed(cell: Vector2i, state: int) -> void:
	if not astar.is_in_boundsv(cell):
		return
	astar.set_point_solid(cell, is_wall(cell) or state == SnowGrid.Cell.DRIFT)
	astar.set_point_weight_scale(cell, GameState.SNOW_PATH_WEIGHT[state])


func _mark_cabinet_cells() -> void:
	for cab: Node2D in get_tree().get_nodes_in_group("cabinet"):
		var c := world_to_cell(cab.global_position)
		for dx in range(-2, 3):
			for dy in range(-2, 2):
				_no_snow_cells[c + Vector2i(dx, dy)] = true


func _setup_camera_limits() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var top_left := floor_layer.to_global(Vector2(map_rect.position * GameState.TILE))
	var bottom_right := floor_layer.to_global(Vector2(map_rect.end * GameState.TILE))
	cam.limit_left = int(top_left.x)
	cam.limit_top = int(top_left.y)
	cam.limit_right = int(bottom_right.x)
	cam.limit_bottom = int(bottom_right.y)


# ---------------------------------------------------------------- тестовая арена 60×34
## Запасная тестовая арена: грубая раскладка секторов карты.
func _build_test_layout() -> void:
	var w := 60
	var h := 34
	for x in w:
		for y in h:
			floor_layer.set_cell(Vector2i(x, y), 0, Vector2i(absi(x * 3 + y * 5) % 4, 0))
	# внешние стены
	_wall_rect(Rect2i(0, 0, w, 1))
	_wall_rect(Rect2i(0, h - 1, w, 1))
	_wall_rect(Rect2i(0, 0, 1, h))
	_wall_rect(Rect2i(w - 1, 0, 1, h))
	# База: комната x1..11, три узких подхода (Левый проход, Под столом, За диваном)
	_wall_rect(Rect2i(1, 4, 12, 1))
	_wall_rect(Rect2i(1, 29, 12, 1))
	_wall_rect(Rect2i(12, 4, 1, 4))    # над Левым проходом (y 8..10)
	_wall_rect(Rect2i(12, 11, 1, 4))   # между Левым и Под столом (y 15..17)
	_wall_rect(Rect2i(12, 18, 1, 5))   # между Под столом и За диваном (y 23..25)
	_wall_rect(Rect2i(12, 26, 1, 4))
	# стол перед базой - «Под столом»
	_wall_rect(Rect2i(16, 13, 5, 2))
	_wall_rect(Rect2i(16, 18, 5, 2))
	# Камин (верх, без снега)
	_wall_rect(Rect2i(17, 1, 6, 2))
	# Центр - ёлка
	_wall_rect(Rect2i(31, 15, 2, 2))
	# стеллаж и стулья
	_wall_rect(Rect2i(44, 8, 3, 7))
	_wall_rect(Rect2i(25, 21, 2, 3))
	_wall_rect(Rect2i(25, 7, 2, 3))
	# Диван (Нора под ним)
	_wall_rect(Rect2i(38, 24, 6, 2))
	# Нижний коридор
	_wall_rect(Rect2i(13, 28, 7, 1))
	_wall_rect(Rect2i(23, 28, 23, 1))
	_wall_rect(Rect2i(49, 28, 2, 1))
	if no_snow_rects.is_empty():
		no_snow_rects = [Rect2i(15, 1, 10, 6)]


func _wall_rect(r: Rect2i) -> void:
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			walls.set_cell(Vector2i(x, y), 0, Vector2i(0, WALL_ROW))
