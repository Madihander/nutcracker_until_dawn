extends CanvasLayer
## HUD: сердца, орехи, часы, шкаф, оружие, очки, подсказки, полоса короля, прицел.

const HEART_PATH := "res://assets/ui/hud/heart.png"
const CLOCK_PATH := "res://assets/ui/hud/clock_icon.png"
const CROSSHAIR_PATH := "res://assets/ui/hud/crosshair.png"
const ARROW_MARGIN := 14.0

@onready var hearts_box: HBoxContainer = $Hearts
@onready var nuts_label: Label = $Nuts/Label
@onready var clock_icon: TextureRect = $Clock/Icon
@onready var clock_label: Label = $Clock/Label
@onready var info_label: Label = $Info
@onready var cabinet_bar: TextureProgressBar = $CabinetBar
@onready var message_label: Label = $Message
@onready var arrow: Node2D = $CabinetArrow

var _message_time := 0.0
var _toast_time := 0.0
var _heart_full: AtlasTexture
var _heart_empty: AtlasTexture
var _wave_manager: WaveManager
var _last_hour := -1

# Все элементы лежат в hud.tscn - их можно двигать мышкой в редакторе.
# Тексты в сцене - примеры для редактора, при запуске код ставит настоящие.
@onready var _weapon_icon: TextureRect = $Weapon/Icon
@onready var _ammo_label: Label = $Weapon/Ammo
@onready var _matches_label: Label = $Matches/Label
@onready var _mines_label: Label = $Mines
@onready var _hint_label: Label = $Hint
@onready var _toast_label: Label = $Toast
@onready var _boss_box: Control = $BossBox
@onready var _boss_crowns: HBoxContainer = $BossBox/Crowns
@onready var _boss_bar: ProgressBar = $BossBox/Bar
@onready var _crosshair: Sprite2D = $Crosshair
@onready var _tutorial_box: Control = $Tutorial
@onready var _tutorial_label: Label = $Tutorial/Label
@onready var _score_label: Label = $Score
@onready var _combo_label: Label = $Combo
var _combo_pop := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # курсор и подсказки обновляются и на паузе
	_heart_full = StripFrames.frame(HEART_PATH, 3, 0)
	_heart_empty = StripFrames.frame(HEART_PATH, 3, 2)
	_setup_nodes()
	GameState.hearts_changed.connect(_on_hearts_changed)
	GameState.nuts_changed.connect(_on_nuts_changed)
	GameState.inventory_changed.connect(_on_inventory_changed)
	GameState.toast.connect(_on_toast)
	GameState.tutorial_hint.connect(_on_tutorial_hint)
	GameState.score_changed.connect(_on_score_changed)
	_on_score_changed(GameState.score(), GameState.combo_mult())
	_on_hearts_changed(GameState.hearts, GameState.max_hearts)
	_on_nuts_changed(GameState.nuts)
	message_label.text = ""
	_connect_world.call_deferred()


func _connect_world() -> void:
	_wave_manager = get_tree().get_first_node_in_group("wave_manager")
	if _wave_manager:
		_wave_manager.message.connect(show_message)
		_wave_manager.boss_spawned.connect(_on_boss_spawned)
		if is_instance_valid(_wave_manager.boss):
			_on_boss_spawned(_wave_manager.boss)
	var cabinet := get_tree().get_first_node_in_group("cabinet") as Cabinet
	if cabinet:
		cabinet.hp_changed.connect(_on_cabinet_hp)
		_on_cabinet_hp(cabinet.hp, GameState.CABINET_HP)
	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		player.weapon_switched.connect(func(_g: bool) -> void: _on_inventory_changed())
	_on_inventory_changed()


## Панель обучения (Tutorial): пустой текст - спрятать.
func _on_tutorial_hint(text: String) -> void:
	_tutorial_label.text = text
	_tutorial_box.visible = text != ""
	_tutorial_box.reset_size()


func show_message(text: String, duration: float) -> void:
	message_label.text = text
	_message_time = duration


func _process(delta: float) -> void:
	if _message_time > 0.0:
		_message_time -= delta
		if _message_time <= 0.0:
			message_label.text = ""
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast_label.modulate.a = clampf(_toast_time * 2.0, 0.0, 1.0)
	_update_clock()
	_update_info()
	_update_arrow()
	_update_hint()
	_update_cursor()
	if _combo_pop > 0.0:
		_combo_pop = maxf(_combo_pop - delta * 4.0, 0.0)
		_combo_label.scale = Vector2.ONE * (1.0 + 0.3 * _combo_pop)


func _update_clock() -> void:
	var hour := int(GameState.current_wave().hour)
	if hour == _last_hour:
		return
	_last_hour = hour
	clock_label.text = "%02d:00" % hour
	# у иконки 5 кадров: растягиваем их на всю ночь, последний - час короля
	var last := maxi(1, GameState.boss_wave_index())
	clock_icon.texture = StripFrames.frame(CLOCK_PATH, 5, clampi(roundi(4.0 * GameState.wave_index / last), 0, 4))


func _update_info() -> void:
	if _wave_manager == null:
		return
	match _wave_manager.state:
		WaveManager.State.WAVE:
			info_label.text = tr("Осталось мышей: %d") % _wave_manager.enemies_left()
		WaveManager.State.BREAK:
			info_label.text = tr("Перерыв: %d с  (Enter: в бой)") % ceili(_wave_manager.break_time_left)
		WaveManager.State.BOSS:
			info_label.text = tr("Мышиный король")
		_:
			info_label.text = ""


func _update_arrow() -> void:
	var cabinet := get_tree().get_first_node_in_group("cabinet") as Cabinet
	if cabinet == null:
		arrow.visible = false
		return
	var screen := cabinet.get_global_transform_with_canvas().origin
	var rect := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).grow(-ARROW_MARGIN)
	if rect.has_point(screen):
		arrow.visible = false
		return
	# когда шкаф грызут - стрелка мигает
	arrow.visible = not cabinet.is_under_attack() or int(Time.get_ticks_msec() / 200) % 2 == 0
	arrow.modulate = Color(1, 0.35, 0.35) if cabinet.is_under_attack() else Color.WHITE
	arrow.position = Vector2(clampf(screen.x, rect.position.x, rect.end.x), clampf(screen.y, rect.position.y, rect.end.y))
	arrow.rotation = (screen - rect.get_center()).angle()


## Подсказка «E - …», когда рядом что-то, с чем можно взаимодействовать.
func _update_hint() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	var text := ""
	if player and not player.dead and not player.input_locked:
		for node: Node in get_tree().get_nodes_in_group("interactables"):
			if node.can_interact(player):
				text = tr(node.interact_hint())
				break
		var cabinet := get_tree().get_first_node_in_group("cabinet") as Cabinet
		if text == "" and cabinet and cabinet.hp < GameState.CABINET_HP \
				and cabinet.distance_to(player.global_position) < GameState.CABINET_REPAIR_DISTANCE:
			text = tr("Держи E, чтобы чинить шкаф")
	_hint_label.text = text


## Во время боя вместо курсора - прицел; в меню и диалогах - обычная стрелка.
func _update_cursor() -> void:
	var ui_open := get_tree().paused
	var shop := get_tree().get_first_node_in_group("shop_ui")
	if shop and shop.is_open():
		ui_open = true
	_crosshair.visible = not ui_open
	_crosshair.position = get_viewport().get_mouse_position()
	var mode := Input.MOUSE_MODE_VISIBLE if ui_open else Input.MOUSE_MODE_HIDDEN
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode


func _on_hearts_changed(current: int, max_value: int) -> void:
	for child in hearts_box.get_children():
		child.queue_free()
	for i in max_value:
		var rect := TextureRect.new()
		rect.texture = _heart_full if i < current else _heart_empty
		hearts_box.add_child(rect)


func _on_nuts_changed(value: int) -> void:
	nuts_label.text = str(value)


func _on_cabinet_hp(hp: float, max_hp: float) -> void:
	cabinet_bar.max_value = max_hp
	cabinet_bar.value = hp


func _on_inventory_changed() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	var w := GameState.gun()
	var gun_in_hand := player != null and player.using_gun and w != null
	var icon_path := "res://assets/ui/icons/icon_%s.png" % (w.id if gun_in_hand else "sabre")
	_weapon_icon.texture = load(icon_path) if ResourceLoader.exists(icon_path) else null
	if gun_in_hand:
		_ammo_label.text = "%d / %d" % [GameState.gun_ammo, GameState.magazine_size()]
		if w.ammo_type == "dragee":
			_ammo_label.text += "  (+%d)" % GameState.dragees
		_ammo_label.add_theme_color_override("font_color", UIStyle.RED if GameState.gun_ammo == 0 else UIStyle.CREAM)
	else:
		_ammo_label.text = tr("Сабля") + ("   [2] %s %d/%d" % [tr(w.display_name), GameState.gun_ammo, GameState.magazine_size()] if w else "")
		_ammo_label.add_theme_color_override("font_color", UIStyle.CREAM)
	_matches_label.text = "%d" % GameState.matches
	var extra: PackedStringArray = []
	if GameState.mines > 0:
		extra.append(tr("Мины: %d") % GameState.mines)
	if GameState.coal > 0:
		extra.append(tr("Уголь: %d") % GameState.coal)
	_mines_label.text = "   ".join(extra)


## Очки и серия убийств: «Серия ×N» появляется со второго множителя и подпрыгивает при росте.
func _on_score_changed(score: int, mult: int) -> void:
	_score_label.text = tr("Очки: %d") % score
	var text := tr("Серия ×%d") % mult if mult > 1 else ""
	if text != _combo_label.text and mult > 1:
		_combo_pop = 1.0
	_combo_label.text = text


func _on_toast(text: String) -> void:
	_toast_label.text = text
	_toast_time = 2.5
	_toast_label.modulate.a = 1.0


func _on_boss_spawned(boss: MouseKing) -> void:
	_boss_box.visible = true
	boss.heads_changed.connect(_on_boss_heads)
	boss.tree_exited.connect(func() -> void: _boss_box.visible = false)
	_on_boss_heads(boss.alive_heads(), boss.current_head_hp())


func _on_boss_heads(alive: int, current_hp: int) -> void:
	for i in _boss_crowns.get_child_count():
		(_boss_crowns.get_child(i) as CanvasItem).modulate = Color.WHITE if i < alive else Color(0.25, 0.25, 0.3)
	_boss_bar.value = current_hp


# ---------------------------------------------------------------- подготовка узлов из сцены
func _setup_nodes() -> void:
	_toast_label.text = ""
	_hint_label.text = ""
	_tutorial_box.visible = false
	_combo_label.text = ""
	_combo_label.pivot_offset = Vector2(_combo_label.size.x, 7)
	_boss_box.visible = false
	_boss_bar.max_value = GameState.KING_HEAD_HP
	# корон в сцене 7; если голов у короля станет другое число - подгоняем
	while _boss_crowns.get_child_count() < GameState.KING_HEADS:
		_boss_crowns.add_child(_boss_crowns.get_child(0).duplicate())
	while _boss_crowns.get_child_count() > GameState.KING_HEADS:
		var extra := _boss_crowns.get_child(_boss_crowns.get_child_count() - 1)
		_boss_crowns.remove_child(extra)
		extra.queue_free()
