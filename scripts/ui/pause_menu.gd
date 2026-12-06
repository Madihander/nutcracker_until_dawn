extends CanvasLayer
## Пауза по Esc: продолжить, начать час заново, в главное меню, выйти.

var _root: Control
var _first: Button


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.theme = UIStyle.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.add_child(UIStyle.dim(0.6))
	var title := UIStyle.label("Пауза", Vector2(0, 90), 20, UIStyle.GOLD)
	title.size.x = 640
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(title)
	var box := VBoxContainer.new()
	box.position = Vector2(250, 140)
	box.add_theme_constant_override("separation", 6)
	_root.add_child(box)
	_first = UIStyle.button("Продолжить", close)
	box.add_child(_first)
	box.add_child(UIStyle.button("Начать час заново", _retry))
	box.add_child(UIStyle.button("В главное меню", _to_menu))
	box.add_child(UIStyle.button("Выйти из игры", func() -> void: get_tree().quit()))
	for b in box.get_children():
		(b as Button).custom_minimum_size = Vector2(140, 20)
	var help := UIStyle.label(tr("WASD: ходить   ЛКМ: бить/стрелять   Shift/Пробел: рывок   1/2/Q: оружие") + "\n" + tr("R: снег в ствол   F: спичка   G: мина   E: магазин / держать у шкафа, чтобы чинить   C: уголь в камин"),
		Vector2(0, 280), 9, UIStyle.CREAM)
	help.size.x = 640
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(help)
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	get_viewport().set_input_as_handled()
	if visible:
		close()
	elif not get_tree().paused:
		open()


func open() -> void:
	visible = true
	get_tree().paused = true
	Sfx.play("sfx_ui_pause")
	_first.grab_focus()


func close() -> void:
	visible = false
	get_tree().paused = false
	Sfx.play("sfx_ui_unpause")


func _retry() -> void:
	close()
	var wm := get_tree().get_first_node_in_group("wave_manager") as WaveManager
	if wm:
		wm.retry_hour()


## Выход в меню посреди ночи - ночь заканчивается, её очки идут в таблицу рекордов.
func _to_menu() -> void:
	GameState.submit_record(false)
	get_tree().paused = false
	Sfx.stop_loops()
	get_tree().change_scene_to_file("res://scenes/ui/title_screen.tscn")
