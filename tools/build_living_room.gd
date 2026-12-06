extends Node
## Стартовая расстановка гостиной. Устарела: карту правят в редакторе, запуск перезапишет living_room.tscn.

const OUT := "res://scenes/levels/living_room.tscn"
const W := 76
const H := 40
const T := 16
const WALL := Vector2i(0, 6)  ## строка 6 тайлсета - стена/мебель с коллизией

var room: Node2D
var floor_layer: TileMapLayer
var walls: TileMapLayer
var props: Node2D
var entities: Node2D


func _ready() -> void:
	var tileset: TileSet = load("res://resources/tiles/tileset.tres")
	room = Node2D.new()
	room.name = "LivingRoom"
	room.set_script(load("res://scripts/world/level.gd"))
	room.set("generate_test_layout", false)
	# Камин и кресла - тёплый угол без снега
	room.set("no_snow_rects", [Rect2i(60, 9, 15, 15)] as Array[Rect2i])

	floor_layer = _layer("Floor", tileset)
	floor_layer.collision_enabled = false
	var snow := _layer("Snow", tileset)
	snow.set_script(load("res://scripts/world/snow_grid.gd"))
	walls = _layer("Walls", tileset)
	props = _node("Props")
	entities = _node("Entities")

	for x in W:
		for y in H:
			floor_layer.set_cell(Vector2i(x, y), 0, Vector2i(absi(x * 3 + y * 5) % 4, 0))
	# стены комнаты: верхняя толще (в ¾ видна её «стена»)
	_wall(0, 0, W, 2)
	_wall(0, H - 1, W, 1)
	_wall(0, 0, 1, H)
	_wall(W - 1, 0, 1, H)

	_windows_and_wall_decor()
	_base_corner()
	_center()
	_right_side()
	_markers()

	_own(room)
	var packed := PackedScene.new()
	var err := packed.pack(room)
	if err == OK:
		err = ResourceSaver.save(packed, OUT)
	print("living_room: ", "сохранено в " + OUT if err == OK else "ошибка %d" % err)
	room.free()
	get_tree().quit(0 if err == OK else 1)


# ---------------------------------------------------------------- части комнаты
func _windows_and_wall_decor() -> void:
	# Окна в верхней стене: левое x 11–18 (над базой), правое x 55–62
	_sprite(props, "WindowLeft", "res://assets/props/window.png", Vector2(15 * T, T), Vector2(8, 2), 3, false)
	_sprite(props, "WindowRight", "res://assets/props/window.png", Vector2(59 * T, T), Vector2(8, 2), 3, false)
	# Доп. декор 2: картина / подсвечники на стене между окнами
	_sprite(props, "WallPainting", "res://assets/props/wall_painting.png", Vector2(37 * T, T), Vector2(6, 1.5), 1, false)


func _base_corner() -> void:
	# Шкаф с игрушками - в левом нижнем углу, база x 1–15, y 23–38
	var cabinet := _instance("res://scenes/props/cabinet.tscn", "Cabinet", Vector2(6 * T, 35 * T))
	entities.add_child(cabinet)
	# Северная граница базы (y 21–22): стулья, книжный шкаф; Левый проход x 9–11; сундук x 12–16
	_furniture("ChairN1", "res://assets/props/chair.png", Rect2i(1, 21, 2, 2))
	_furniture("ChairN2", "res://assets/props/chair.png", Rect2i(3, 21, 2, 2))
	_furniture("BookcaseBase", "res://assets/props/bookcase.png", Rect2i(5, 21, 4, 2))
	_furniture("ToyChest", "res://assets/props/toy_chest.png", Rect2i(12, 21, 5, 2))
	# Стол: столешница сверху (y 23) и спереди (y 27), под ней проход y 24–26 - «Под столом»
	_wall(16, 23, 20, 1)
	_wall(16, 27, 20, 1)
	var shadow := _sprite(props, "TableTop", "res://assets/props/table_shadow.png",
		Vector2(26 * T, 25.5 * T), Vector2(20, 5), 1, false)
	shadow.z_index = 5  # столешница поверх мышей и Щелкунчика под столом
	# Диван x 16–37, y 28–35; за ним проход y 36–38 - «За диваном»
	_furniture("Sofa", "res://assets/props/sofa.png", Rect2i(16, 28, 22, 8))
	var hole := _sprite(props, "MouseHole", "res://assets/props/mouse_hole.png", Vector2(38 * T + 4, 32.5 * T), Vector2(1, 1), 2, false)
	hole.rotation = -PI / 2
	# Левая стена над базой: игрушки, книги, стулья (как в концепте), шарик-декор
	_furniture("ToysLeft", "res://assets/props/toys.png", Rect2i(1, 7, 2, 2))
	_furniture("BooksLeft", "res://assets/props/books_stack.png", Rect2i(1, 10, 2, 2))
	_furniture("ChairL1", "res://assets/props/chair.png", Rect2i(1, 15, 2, 2))
	_furniture("ChairL2", "res://assets/props/chair.png", Rect2i(4, 16, 2, 2))
	_decor("OrnamentL", Vector2(4.5 * T, 11.5 * T))


func _center() -> void:
	# Доп. декор 1: игрушечный замок (или железная дорога)
	_furniture_round("ToyCastle", "res://assets/props/toy_castle.png", Vector2(22.5, 14.5), 2.5)
	_decor("TreeOrnamentsBox", Vector2(28 * T, 17 * T), "res://assets/props/toys.png")
	_decor("OrnamentC", Vector2(29 * T, 21 * T))
	# Ёлка: ствол-круг r 3.5, вокруг - 6 кучек подарков на r 7 с проходами между ними
	var c := Vector2(40, 14)
	for x in range(-4, 5):
		for y in range(-4, 5):
			if Vector2(x, y).length() <= 3.5:
				_wall(int(c.x) + x, int(c.y) + y, 1, 1)
	_sprite(entities, "Tree", "res://assets/props/tree.png", (c + Vector2(0.5, 4)) * T, Vector2(7, 7), 2, true)
	for i in 6:
		var a := deg_to_rad(30.0 + 60.0 * i)
		var p := (c + Vector2(cos(a), sin(a)) * 7.0).round()
		_furniture("Gifts%d" % (i + 1), "res://assets/props/gifts.png", Rect2i(int(p.x) - 1, int(p.y) - 1, 2, 2))


func _right_side() -> void:
	_furniture("ToysWindow", "res://assets/props/toys.png", Rect2i(52, 3, 2, 2))
	_decor("OrnamentClock", Vector2(67 * T, 3 * T))
	# Часы Дроссельмейера - правый верхний угол, дальний от шкафа
	entities.add_child(_instance("res://scenes/props/shop_clock.tscn", "ShopClock", Vector2(72 * T, 4 * T)))
	# Доп. декор 3: деревянная лошадка
	_furniture_round("RockingHorse", "res://assets/props/rocking_horse.png", Vector2(58.5, 10.5), 2.0)
	# Камин у правой стены (x 73–74, y 15–18), перед ним два кресла
	_wall(73, 15, 2, 4)
	var fire := _instance("res://scenes/props/fireplace.tscn", "Fireplace", Vector2(74 * T, 17 * T))
	entities.add_child(fire)
	_furniture("Armchair1", "res://assets/props/armchair.png", Rect2i(65, 12, 2, 2))
	_furniture("Armchair2", "res://assets/props/armchair.png", Rect2i(65, 20, 2, 2))
	# Доп. декор 4: рояль
	_furniture("Piano", "res://assets/props/piano.png", Rect2i(51, 24, 9, 6))
	# Низ справа: игрушки, книги, шарики
	_furniture("ToysBottom", "res://assets/props/toys.png", Rect2i(56, 35, 2, 2))
	_furniture("BookcaseBottom", "res://assets/props/bookcase.png", Rect2i(59, 37, 4, 2))
	_furniture("BooksBottom", "res://assets/props/books_stack.png", Rect2i(48, 37, 2, 2))
	_decor("OrnamentBR", Vector2(64.5 * T, 36 * T))
	_decor("OrnamentBM", Vector2(46.5 * T, 37.5 * T))


func _markers() -> void:
	var start := _node("PlayerStart", Marker2D) as Marker2D
	start.position = Vector2(9.5 * T, 30.5 * T)
	var player := _instance("res://scenes/player/player.tscn", "Player", start.position)
	entities.add_child(player)
	# Правое окно: и вход мышей, и снег. Левое: только снег (оно над базой).
	var win_r := _node("SpawnWindow", Marker2D) as Marker2D
	win_r.position = Vector2(59 * T, 3 * T)
	win_r.add_to_group("mouse_spawn", true)
	win_r.add_to_group("snow_source", true)
	var win_l := _node("SnowWindowLeft", Marker2D) as Marker2D
	win_l.position = Vector2(15 * T, 3 * T)
	win_l.add_to_group("snow_source", true)
	# Нора - у правого торца дивана
	var burrow := _node("SpawnBurrow", Marker2D) as Marker2D
	burrow.position = Vector2(39 * T, 32.5 * T)
	burrow.add_to_group("mouse_spawn", true)


# ---------------------------------------------------------------- помощники
func _layer(n: String, tileset: TileSet) -> TileMapLayer:
	var l := TileMapLayer.new()
	l.name = n
	l.tile_set = tileset
	room.add_child(l)
	return l


func _node(n: String, type = Node2D) -> Node:
	var node: Node = type.new()
	node.name = n
	room.add_child(node)
	return node


func _wall(x: int, y: int, w: int, h: int) -> void:
	for cx in range(x, x + w):
		for cy in range(y, y + h):
			walls.set_cell(Vector2i(cx, cy), 0, WALL)


## Мебель: тайлы стен на площади r + спрайт, растянутый на эту площадь.
## Спрайт в Entities (сортировка по y), его точка - у переднего края мебели.
func _furniture(n: String, tex: String, r: Rect2i) -> Sprite2D:
	_wall(r.position.x, r.position.y, r.size.x, r.size.y)
	var pos := Vector2(r.position.x + r.size.x * 0.5, r.end.y) * T
	return _sprite(entities, n, tex, pos, Vector2(r.size), 1, true)


func _furniture_round(n: String, tex: String, center: Vector2, radius: float) -> void:
	var r := ceili(radius)
	for x in range(-r, r + 1):
		for y in range(-r, r + 1):
			if Vector2(x, y).length() <= radius:
				_wall(int(center.x) + x, int(center.y) + y, 1, 1)
	_sprite(entities, n, tex, (center + Vector2(0.5, radius + 0.5)) * T, Vector2(radius * 2 + 1, radius * 2 + 1), 1, true)


## Декор без коллизии (шарики, коробка игрушек) - просто картинка на полу.
func _decor(n: String, pos: Vector2, tex: String = "res://assets/props/ornament.png") -> void:
	_sprite(props, n, tex, pos, Vector2.ZERO)


## size_cells - площадь в клетках (0 - простая картинка как есть). frames - кадров в ленте.
## С площадью получается FitSprite: болванку растягивает, арт нужной ширины ставит 1:1.
func _sprite(parent: Node, n: String, tex: String, pos: Vector2, size_cells: Vector2, frames: int = 1,
		anchor_bottom: bool = false) -> Sprite2D:
	var s: Sprite2D = FitSprite.new() if size_cells != Vector2.ZERO else Sprite2D.new()
	s.name = n
	s.texture = load(tex)
	s.hframes = frames
	s.position = pos
	if s is FitSprite:
		(s as FitSprite).anchor_bottom = anchor_bottom
		(s as FitSprite).fit = size_cells * T
	parent.add_child(s)
	return s


func _instance(path: String, n: String, pos: Vector2) -> Node2D:
	var node := (load(path) as PackedScene).instantiate() as Node2D
	node.name = n
	node.position = pos
	return node


## Владелец - корень сцены, иначе узлы не сохранятся. Внутренности вложенных сцен не трогаем.
func _own(node: Node) -> void:
	for child in node.get_children():
		child.owner = room
		if child.scene_file_path == "":
			_own(child)
