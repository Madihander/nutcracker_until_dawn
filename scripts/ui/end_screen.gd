extends CanvasLayer
## Экраны конца: поражение («Повторить час») и рассвет со статистикой, очками и рекордом.

var _root: Control
var _title: Label
var _sub: Label
var _buttons: VBoxContainer
var _bg: ColorRect
var _name_row: HBoxContainer
var _name_edit: LineEdit


func _ready() -> void:
	add_to_group("end_screen")
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.theme = UIStyle.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_bg = UIStyle.dim(0.7)
	_root.add_child(_bg)
	_title = UIStyle.label("", Vector2(0, 70), 24, UIStyle.GOLD)
	_title.size.x = 640
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_title)
	_sub = UIStyle.label("", Vector2(80, 120), 11, UIStyle.CREAM, 480)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_sub)
	_buttons = VBoxContainer.new()
	_buttons.position = Vector2(250, 220)
	_buttons.add_theme_constant_override("separation", 6)
	_root.add_child(_buttons)
	_name_row = HBoxContainer.new()
	_name_row.position = Vector2(200, 236)
	_name_row.add_theme_constant_override("separation", 6)
	_name_row.add_child(UIStyle.label("Имя для таблицы:", Vector2.ZERO, 10, UIStyle.GOLD))
	_name_edit = LineEdit.new()
	_name_edit.custom_minimum_size = Vector2(110, 18)
	_name_edit.max_length = GameState.PLAYER_NAME_MAX
	_name_edit.add_theme_font_size_override("font_size", 10)
	_name_edit.text_submitted.connect(_on_name_submitted)
	_name_edit.focus_exited.connect(_save_name)
	_name_row.add_child(_name_edit)
	_name_row.visible = false
	_root.add_child(_name_row)
	visible = false


func show_defeat(title: String, subtitle: String) -> void:
	_bg.color = Color(0.1, 0.0, 0.02, 0.75)
	_layout(70, 120, 220, false)
	var text := tr(subtitle) + "\n\n" + tr("Очки: %d") % GameState.score()
	_show(tr(title), text, [["Повторить час", _retry], ["В главное меню", _give_up]])


func show_dawn() -> void:
	_bg.color = Color(1.0, 0.85, 0.6, 0.55)
	var s := GameState.stats
	var cabinet := get_tree().get_first_node_in_group("cabinet") as Cabinet
	var mins := int(float(s.get("time", 0.0)) / 60.0)
	var wm := get_tree().get_first_node_in_group("wave_manager") as WaveManager
	var bonus: PackedStringArray = []
	for pair: Array in (wm.dawn_bonus if wm else []):
		bonus.append("%s +%d" % [tr(pair[0]), pair[1]])
	var place := GameState.submit_record(true)
	var text := "\n".join([
		tr("Игрушки спасены. Щелкунчик держится до первых лучей."), "",
		tr("Мышей повержено: %d") % int(s.get("kills", 0)) + "    " + tr("Орешков собрано: %d") % int(s.get("nuts", 0)),
		tr("Шкаф: %d / %d HP") % [int(cabinet.hp) if cabinet else 0, int(GameState.CABINET_HP)] + "    "
			+ tr("Время ночи: %d мин %02d с") % [mins, int(float(s.get("time", 0.0))) % 60],
		"", " · ".join(bonus),
		tr("Очки: %d") % GameState.score(),
		tr("Место в таблице рекордов: %d") % (place + 1) if place >= 0 else tr("В таблицу рекордов не хватило очков")])
	_layout(36, 76, 266, place >= 0)
	_show("Рассвет", text, [["Играть снова", _again], ["В главное меню", _to_menu]])
	if place >= 0:
		_name_edit.text = GameState.player_name
		_name_edit.placeholder_text = tr("Щелкунчик")
		_name_edit.grab_focus.call_deferred()


func _layout(title_y: float, sub_y: float, buttons_y: float, name_row: bool) -> void:
	_title.position.y = title_y
	_sub.position.y = sub_y
	_buttons.position.y = buttons_y
	_name_row.visible = name_row
	_name_row.reset_size()
	_name_row.position.x = roundf((640.0 - _name_row.get_combined_minimum_size().x) * 0.5)


func _show(title: String, subtitle: String, buttons: Array) -> void:
	_title.text = title
	_sub.text = subtitle
	for c in _buttons.get_children():
		c.queue_free()
	var first: Button = null
	for spec in buttons:
		var b := UIStyle.button(spec[0], spec[1])
		b.custom_minimum_size = Vector2(140, 20)
		_buttons.add_child(b)
		if first == null:
			first = b
	visible = true
	get_tree().paused = true
	if not _name_row.visible:
		first.grab_focus.call_deferred()


func _on_name_submitted(_text: String) -> void:
	_save_name()
	for c in _buttons.get_children():
		if not c.is_queued_for_deletion():
			(c as Button).grab_focus()
			return


func _save_name() -> void:
	if _name_row.visible and _name_edit.text.strip_edges() != GameState.player_name:
		GameState.rename_record(_name_edit.text)


func _retry() -> void:
	visible = false
	get_tree().paused = false
	var wm := get_tree().get_first_node_in_group("wave_manager") as WaveManager
	if wm:
		wm.retry_hour()


func _again() -> void:
	_save_name()
	get_tree().paused = false
	get_tree().reload_current_scene()


## После поражения ночь заканчивается: записываем её в таблицу и уходим в меню.
func _give_up() -> void:
	GameState.submit_record(false)
	_to_menu()


func _to_menu() -> void:
	_save_name()
	get_tree().paused = false
	Sfx.stop_loops()
	get_tree().change_scene_to_file("res://scenes/ui/title_screen.tscn")
