class_name SnowGrid
extends TileMapLayer
## Снег: пол → снег1 → снег2 → сугроб; спичка → вода → лёд. Края снега скругляются.

signal cell_changed(cell: Vector2i, state: int)

enum Cell { FLOOR, SNOW1, SNOW2, DRIFT, WATER, ICE }

## Строка в tileset.png для каждого состояния (см. assets/tiles/tileset.txt)
const ATLAS_ROW := {Cell.SNOW1: 1, Cell.SNOW2: 2, Cell.DRIFT: 3, Cell.WATER: 4, Cell.ICE: 5}
const ACTOR_CLEARANCE := 14.0  ## не наваливать сугроб прямо на персонажа
const CELL := 16
const EDGE_SOURCE := 1                    ## источник тайлсета со скруглёнными краями (строится в _ready)
const ROUNDED := [Cell.SNOW2, Cell.DRIFT]  ## у этих клеток скругляются края
const EDGE_DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]  ## С, В, Ю, З
const CORNER_RADIUS := 7.0                ## радиус скругления угла, px (у сугроба +1)
const EDGE_TRIM: Array[int] = [1, 1, 2, 2, 1, 0, 1, 2, 2, 1, 1, 1, 2, 1, 0, 1]  ## неровный срез края, px
const DRIFT_PHYSICS_LAYER := 1            ## слой коллизии сугробов в tileset.tres

var level: Level

var _cells := {}         ## Vector2i -> Cell (хранятся только не-FLOOR)
var _silent := false     ## восстановление чекпоинта - без звуков
var _water_timers := {}  ## Vector2i -> секунды до замерзания
var _bed: TileMapLayer   ## подушка из снега ур.2 под снегом ур.2 и сугробами (скруглённые края)


func _ready() -> void:
	_build_edge_source()
	_bed = TileMapLayer.new()
	_bed.name = "SnowBed"
	_bed.tile_set = tile_set
	_bed.collision_enabled = false
	_bed.show_behind_parent = true  # под сугробами, но над полом
	add_child(_bed)


func _exit_tree() -> void:
	# тайлсет общий для всех уровней: атлас краёв живёт только пока жив уровень
	if tile_set != null and tile_set.has_source(EDGE_SOURCE):
		tile_set.remove_source(EDGE_SOURCE)


func _process(delta: float) -> void:
	if _water_timers.is_empty():
		return
	for cell: Vector2i in _water_timers.keys():
		_water_timers[cell] -= delta
		if _water_timers[cell] <= 0.0:
			set_state(cell, Cell.ICE)


# ---------------------------------------------------------------- чтение
func get_state(cell: Vector2i) -> int:
	return _cells.get(cell, Cell.FLOOR)


func world_to_cell(world_pos: Vector2) -> Vector2i:
	return local_to_map(to_local(world_pos))


func cell_to_world(cell: Vector2i) -> Vector2:
	return to_global(map_to_local(cell))


func state_at(world_pos: Vector2) -> int:
	return get_state(world_to_cell(world_pos))


func speed_mult_at(world_pos: Vector2) -> float:
	var s := state_at(world_pos)
	if s == Cell.DRIFT:
		return GameState.SNOW_SPEED_MULT[Cell.SNOW2]  # застрявший выбирается медленно
	return GameState.SNOW_SPEED_MULT[s]


func is_ice_at(world_pos: Vector2) -> bool:
	return state_at(world_pos) == Cell.ICE


# ---------------------------------------------------------------- запись
func set_state(cell: Vector2i, state: int) -> void:
	if state == Cell.FLOOR:
		_cells.erase(cell)
	else:
		_cells[cell] = state
	_draw_cell(cell)
	for dir: Vector2i in EDGE_DIRS:  # соседям тоже меняется скругление краёв
		if get_state(cell + dir) in ROUNDED:
			_draw_cell(cell + dir)
	if state == Cell.WATER:
		_water_timers[cell] = GameState.WATER_FREEZE_TIME
	else:
		if state == Cell.ICE and _water_timers.has(cell):
			Sfx.play_at("sfx_ice_freeze", cell_to_world(cell), 0.1, 0.5)
		_water_timers.erase(cell)
	if state == Cell.DRIFT and not _silent:
		Sfx.play_at("sfx_snow_drift", cell_to_world(cell), 0.1, 0.3)
	cell_changed.emit(cell, state)


## Выпадение снега: count клеток, большая часть - у источников (окно).
func add_snow(count: int) -> void:
	if level == null:
		return
	for i in count:
		for attempt in 20:
			var cell := _pick_cell()
			if level.is_snowable(cell) and _increase(cell):
				break


## Снимает один уровень снега (перезарядка снежного оружия / «копнуть»).
func remove_level(cell: Vector2i) -> bool:
	match get_state(cell):
		Cell.DRIFT:
			set_state(cell, Cell.SNOW2)
		Cell.SNOW2:
			set_state(cell, Cell.SNOW1)
		Cell.SNOW1:
			set_state(cell, Cell.FLOOR)
		_:
			return false
	return true


## Спичка: всё в радиусе превращается в воду.
func melt(world_pos: Vector2, radius_cells: float = GameState.MATCH_MELT_RADIUS) -> void:
	var center := world_to_cell(world_pos)
	var r := ceili(radius_cells)
	for dx in range(-r, r + 1):
		for dy in range(-r, r + 1):
			var cell := center + Vector2i(dx, dy)
			if Vector2(dx, dy).length() > radius_cells:
				continue
			if level and not level.is_snowable(cell):
				continue
			set_state(cell, Cell.WATER)


## Огонь: снег и сугроб в клетке тают в воду (пол и лёд не трогаем).
func thaw(cell: Vector2i) -> void:
	if get_state(cell) in [Cell.SNOW1, Cell.SNOW2, Cell.DRIFT]:
		set_state(cell, Cell.WATER)


func snapshot() -> Dictionary:
	return _cells.duplicate()


func restore(snap: Dictionary) -> void:
	_silent = true
	for cell: Vector2i in _cells.keys():
		set_state(cell, Cell.FLOOR)
	for cell: Vector2i in snap:
		set_state(cell, snap[cell])
	_silent = false


func used_cells() -> Array:
	return _cells.keys()


## Рассвет: весь снег тает за time секунд, клетки в случайном порядке.
func melt_all(time: float) -> void:
	_silent = true
	var cells := _cells.keys()
	cells.shuffle()
	var per_frame := maxi(1, ceili(cells.size() / maxf(time * 60.0, 1.0)))
	var i := 0
	for cell: Vector2i in cells:
		set_state(cell, Cell.FLOOR)
		i += 1
		if i % per_frame == 0:
			await get_tree().process_frame
	_silent = false


# ---------------------------------------------------------------- скруглённые края
## Снег ур.2 и сугроб рисуются со скруглёнными углами и неровным краем там, где рядом
## нет такого же снега. Снег ур.2 лежит в дочернем слое SnowBed (он же подушка под
## сугробом), сам сугроб - в этом слое и скругляется только по соседним сугробам. Варианты краёв строятся при запуске из строк 2 и 3 tileset.png
## (отдельный источник EDGE_SOURCE), поэтому новый арт снега скругляется сам.
## Атлас краёв: столбец = маска соседей (С=1, В=2, Ю=4, З=8), строки 0–3 - снег ур.2
## (варианты 0–3), строки 4–7 - сугроб. Коллизия сугроба остаётся квадратной, как в AStar.
func _draw_cell(cell: Vector2i) -> void:
	var state := get_state(cell)
	var variant := absi(cell.x * 7 + cell.y * 13) % 4
	# подушка: снег ур.2 под снегом ур.2 и под сугробом, края скруглены по соседям с ур.2+
	if state in ROUNDED and _bed != null:
		_set_rounded(_bed, cell, Cell.SNOW2, _edge_mask(cell, ROUNDED), variant)
	elif _bed != null:
		_bed.erase_cell(cell)
	match state:
		Cell.FLOOR:
			erase_cell(cell)
		Cell.SNOW2:
			if _bed != null:
				erase_cell(cell)  # его рисует подушка
			else:
				set_cell(cell, 0, Vector2i(variant, ATLAS_ROW[state]))
		Cell.DRIFT:
			# сугроб скругляется только по соседним сугробам: вокруг кучи видна подушка из снега
			_set_rounded(self, cell, Cell.DRIFT, _edge_mask(cell, [Cell.DRIFT]), variant)
		_:
			set_cell(cell, 0, Vector2i(variant, ATLAS_ROW[state]))


func _set_rounded(layer: TileMapLayer, cell: Vector2i, state: int, mask: int, variant: int) -> void:
	if mask == 15 or not tile_set.has_source(EDGE_SOURCE):
		layer.set_cell(cell, 0, Vector2i(variant, ATLAS_ROW[state]))
	else:
		layer.set_cell(cell, EDGE_SOURCE, Vector2i(mask, variant + (4 if state == Cell.DRIFT else 0)))


func _edge_mask(cell: Vector2i, joins: Array) -> int:
	var mask := 0
	for i in EDGE_DIRS.size():
		if get_state(cell + EDGE_DIRS[i]) in joins:
			mask |= 1 << i
	return mask


func _build_edge_source() -> void:
	if tile_set == null or tile_set.has_source(EDGE_SOURCE) or not tile_set.has_source(0):
		return
	var base := tile_set.get_source(0) as TileSetAtlasSource
	if base == null or base.texture == null:
		return
	var src := base.texture.get_image()
	if src == null:
		return
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var img := Image.create(16 * CELL, 8 * CELL, false, Image.FORMAT_RGBA8)
	for r in 8:
		var row: int = ATLAS_ROW[Cell.SNOW2] if r < 4 else ATLAS_ROW[Cell.DRIFT]
		var tile := src.get_region(Rect2i((r % 4) * CELL, row * CELL, CELL, CELL))
		for mask in 16:
			img.blit_rect(_cut_tile(tile, mask, r % 4, 0 if r < 4 else 1), Rect2i(0, 0, CELL, CELL), Vector2i(mask * CELL, r * CELL))
	var atlas := TileSetAtlasSource.new()
	atlas.texture = ImageTexture.create_from_image(img)
	atlas.texture_region_size = Vector2i(CELL, CELL)
	tile_set.add_source(atlas, EDGE_SOURCE)
	var square := PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)])
	for r in 8:
		for mask in 16:
			var coords := Vector2i(mask, r)
			atlas.create_tile(coords)
			if r >= 4 and tile_set.get_physics_layers_count() > DRIFT_PHYSICS_LAYER:
				var data := atlas.get_tile_data(coords, 0)
				data.add_collision_polygon(DRIFT_PHYSICS_LAYER)
				data.set_collision_polygon_points(DRIFT_PHYSICS_LAYER, 0, square)


## Обрезает тайл по маске соседей: открытые стороны срезаются на 0–2 px неровно,
## углы между двумя открытыми сторонами скругляются. По срезу - светлый край сверху
## и слева, тень снизу и справа, чтобы куча выглядела объёмной.
func _cut_tile(tile: Image, mask: int, variant: int, inset: int) -> Image:
	var out := tile.duplicate() as Image
	var inside := []
	for y in CELL:
		for x in CELL:
			inside.append(_inside(x, y, mask, variant, inset))
	for y in CELL:
		for x in CELL:
			if not inside[y * CELL + x]:
				out.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var c := tile.get_pixel(x, y)
			if y < CELL - 1 and not inside[(y + 1) * CELL + x]:
				c = c.darkened(0.28)
			elif x < CELL - 1 and not inside[y * CELL + x + 1]:
				c = c.darkened(0.15)
			elif y > 0 and not inside[(y - 1) * CELL + x]:
				c = c.lightened(0.18)
			elif x > 0 and not inside[y * CELL + x - 1]:
				c = c.lightened(0.1)
			out.set_pixel(x, y, c)
	return out


func _inside(x: int, y: int, mask: int, variant: int, inset: int) -> bool:
	var n_open := mask & 1 == 0
	var e_open := mask & 2 == 0
	var s_open := mask & 4 == 0
	var w_open := mask & 8 == 0
	var shift := variant * 5
	if n_open and y < EDGE_TRIM[(x + shift) % CELL] + inset:
		return false
	if s_open and y > CELL - 1 - EDGE_TRIM[(x + shift + 3) % CELL] - inset:
		return false
	if w_open and x < EDGE_TRIM[(y + shift + 7) % CELL] + inset:
		return false
	if e_open and x > CELL - 1 - EDGE_TRIM[(y + shift + 11) % CELL] - inset:
		return false
	var p := Vector2(x + 0.5, y + 0.5)
	var r := CORNER_RADIUS + inset
	var far := CELL - r
	if n_open and w_open and x < r and y < r and p.distance_to(Vector2(r, r)) > r:
		return false
	if n_open and e_open and x >= far and y < r and p.distance_to(Vector2(far, r)) > r:
		return false
	if s_open and e_open and x >= far and y >= far and p.distance_to(Vector2(far, far)) > r:
		return false
	if s_open and w_open and x < r and y >= far and p.distance_to(Vector2(r, far)) > r:
		return false
	return true


# ---------------------------------------------------------------- внутреннее
func _increase(cell: Vector2i) -> bool:
	match get_state(cell):
		Cell.FLOOR, Cell.WATER, Cell.ICE:
			set_state(cell, Cell.SNOW1)
		Cell.SNOW1:
			set_state(cell, Cell.SNOW2)
		Cell.SNOW2:
			if _actor_near(cell) or not level.can_block(cell):
				return false
			set_state(cell, Cell.DRIFT)
		_:
			return false
	return true


func _pick_cell() -> Vector2i:
	# заносы растут: часть снега ложится рядом с уже лежащим
	if not _cells.is_empty() and randf() < GameState.SNOW_CLUSTER_SHARE:
		var near: Vector2i = _cells.keys().pick_random()
		return near + Vector2i(randi_range(-1, 1), randi_range(-1, 1))
	var sources := level.snow_sources()
	if not sources.is_empty() and randf() < GameState.SNOW_SOURCE_SHARE:
		var r := GameState.SNOW_SOURCE_RADIUS
		return sources.pick_random() + Vector2i(randi_range(-r, r), randi_range(-r, r))
	var rect := level.map_rect
	return Vector2i(randi_range(rect.position.x, rect.end.x - 1), randi_range(rect.position.y, rect.end.y - 1))


func _actor_near(cell: Vector2i) -> bool:
	var p := cell_to_world(cell)
	for actor: Node2D in get_tree().get_nodes_in_group("actors"):
		if actor.global_position.distance_to(p) < ACTOR_CLEARANCE:
			return true
	return false
