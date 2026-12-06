extends Control
## Титульный экран: картинка (assets/ui/title_screen.png), название, снег, кнопки.

var _main: VBoxContainer
var _nights: VBoxContainer
var _records: Control
var _records_grid: GridContainer
var _records_tabs := {}
var _records_empty: Label
var _lang_buttons := {}


func _ready() -> void:
	theme = UIStyle.theme()
	Engine.time_scale = 1.0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/title_screen.png")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)
	add_child(_snow())
	var title := UIStyle.label("Щелкунчик", Vector2(0, 34), 32, UIStyle.GOLD)
	title.size.x = 640
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("outline_size", 6)
	add_child(title)
	var sub := UIStyle.label("До рассвета", Vector2(0, 78), 16, UIStyle.CREAM)
	sub.size.x = 640
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sub)
	# главное меню: «Играть» (ТЗ) → выбор длины ночи; язык - внизу справа
	_main = _menu(Vector2(240, 228))
	_add(_main, "Играть", _show_nights).grab_focus.call_deferred()
	_add(_main, "Рекорды", _show_records)
	_add(_main, "Выход", func() -> void: get_tree().quit())
	_nights = _menu(Vector2(230, 196))
	var hint := UIStyle.label("Выбери длину ночи", Vector2.ZERO, 10, UIStyle.GOLD)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nights.add_child(hint)
	_add(_nights, "Короткая ночь · 4 часа", _start.bind("short"))
	_add(_nights, "Ночь · 6 часов", _start.bind("normal"))
	_add(_nights, "Долгая ночь · 10 часов", _start.bind("long"))
	var tip := UIStyle.label("Первый раз? Начни с короткой ночи.", Vector2.ZERO, 8, UIStyle.CREAM)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nights.add_child(tip)
	_add(_nights, "Назад", _show_main)
	_nights.visible = false
	_records = _records_view()
	_records.visible = false
	add_child(_records)
	add_child(_language_row())
	Sfx.music("music_menu")


func _menu(pos: Vector2) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.position = pos
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	return box


func _add(box: VBoxContainer, text: String, action: Callable) -> Button:
	var b := UIStyle.button(text, action)
	b.custom_minimum_size = Vector2(180 if box == _nights else 160, 20)
	box.add_child(b)
	return b


func _show_nights() -> void:
	_main.visible = false
	_nights.visible = true
	(_nights.get_child(1) as Button).grab_focus()


func _show_main() -> void:
	_nights.visible = false
	_records.visible = false
	_main.visible = true
	(_main.get_child(0) as Button).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if (_nights.visible or _records.visible) and event.is_action_pressed("ui_cancel"):
		_show_main()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- рекорды
## Таблица рекордов этого устройства: вкладка на каждую длину ночи, 10 лучших.
func _records_view() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := ColorRect.new()
	panel.color = Color(0.043, 0.055, 0.102, 0.85)
	panel.position = Vector2(110, 104)
	panel.size = Vector2(420, 226)
	root.add_child(panel)
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(120, 110)
	tabs.add_theme_constant_override("separation", 4)
	for mode: String in ["short", "normal", "long"]:
		var b := UIStyle.button(GameState.NIGHT_MODES[mode].name, _fill_records.bind(mode))
		b.custom_minimum_size = Vector2(110, 18)
		b.add_theme_font_size_override("font_size", 9)
		tabs.add_child(b)
		_records_tabs[mode] = b
	var back := UIStyle.button("Назад", _show_main)
	back.custom_minimum_size = Vector2(60, 18)
	back.add_theme_font_size_override("font_size", 9)
	tabs.add_child(back)
	root.add_child(tabs)
	_records_grid = GridContainer.new()
	_records_grid.columns = 6
	_records_grid.position = Vector2(124, 136)
	_records_grid.add_theme_constant_override("h_separation", 14)
	_records_grid.add_theme_constant_override("v_separation", 2)
	root.add_child(_records_grid)
	_records_empty = UIStyle.label("Пока пусто. Сыграй эту ночь первым!", Vector2(124, 160), 9, UIStyle.CREAM)
	root.add_child(_records_empty)
	return root


func _show_records() -> void:
	_main.visible = false
	_records.visible = true
	_fill_records(GameState.night_mode)
	(_records_tabs[GameState.night_mode] as Button).grab_focus()


func _fill_records(mode: String) -> void:
	for loc: String in _records_tabs:
		(_records_tabs[loc] as Button).modulate = Color.WHITE if loc == mode else Color(1, 1, 1, 0.5)
	for c in _records_grid.get_children():
		_records_grid.remove_child(c)
		c.queue_free()
	var list := GameState.records(mode)
	var header := ["№", "Имя", "Очки", "Час", "Мышей", "Дата"]
	for h: String in header:
		_records_grid.add_child(UIStyle.label(h, Vector2.ZERO, 9, UIStyle.GOLD))
	_records_empty.visible = list.is_empty()
	for i in list.size():
		var r: Dictionary = list[i]
		var hour := tr("Рассвет") if bool(r.get("won", false)) else "%02d:00" % int(r.get("hour", 0))
		var cells := ["%d" % (i + 1), str(r.get("name", "")), "%d" % int(r.get("score", 0)), hour,
			"%d" % int(r.get("kills", 0)), str(r.get("date", ""))]
		for j in cells.size():
			var l := UIStyle.label(cells[j], Vector2.ZERO, 9, UIStyle.GOLD if i == 0 else UIStyle.CREAM)
			l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED if j != 0 else l.auto_translate_mode
			_records_grid.add_child(l)


## Языки: названия не переводятся - каждый узнает свой.
func _language_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.position = Vector2(470, 336)
	row.add_theme_constant_override("separation", 4)
	for pair: Array in [["kk", "Қазақша"], ["ru", "Русский"], ["en", "English"]]:
		var b := UIStyle.button(pair[1], _set_language.bind(pair[0]))
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.custom_minimum_size = Vector2(52, 16)
		b.add_theme_font_size_override("font_size", 8)
		row.add_child(b)
		_lang_buttons[pair[0]] = b
	_mark_language()
	return row


func _set_language(locale: String) -> void:
	GameState.set_locale(locale)
	_mark_language()


func _mark_language() -> void:
	for loc: String in _lang_buttons:
		(_lang_buttons[loc] as Button).modulate = Color.WHITE if TranslationServer.get_locale().begins_with(loc) else Color(1, 1, 1, 0.5)


func _start(mode: String) -> void:
	Sfx.play("sfx_ui_start")
	GameState.night_mode = mode
	GameState.prologue_seen = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _snow() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = Vector2(320, -10)
	p.amount = 80
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(340, 4)
	p.direction = Vector2(-0.3, 1)
	p.spread = 15.0
	p.gravity = Vector2(0, 8)
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 45.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	p.color = Color(0.9, 0.95, 1.0, 0.85)
	return p
