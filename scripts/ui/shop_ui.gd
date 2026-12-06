extends CanvasLayer
## Окно магазина: товары из GameState.shop_entries(), игра при этом не на паузе.

var _root: Control
var _list: VBoxContainer
var _nuts: Label
var _desc: Label
var _timer: Label
var _entries: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("shop_ui")
	layer = 10
	_root = Control.new()
	_root.theme = UIStyle.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.add_child(UIStyle.dim(0.35))
	var panel := UIStyle.panel("res://assets/ui/shop_panel.png", Rect2(110, 24, 420, 312), UIStyle.SHOP_MARGIN)
	_root.add_child(panel)
	# циферблат-украшение по центру верхней кромки (отдельная картинка, не растягивается)
	if ResourceLoader.exists("res://assets/ui/shop_dial.png"):
		var dial := TextureRect.new()
		dial.texture = load("res://assets/ui/shop_dial.png")
		dial.position = Vector2((420 - dial.texture.get_width()) / 2.0, 4 - dial.texture.get_height() / 2.0)
		panel.add_child(dial)
	panel.add_child(UIStyle.label("Часы Дроссельмейера", Vector2(12, 8), 14, UIStyle.GOLD))
	_nuts = UIStyle.label("", Vector2(300, 10), 12, UIStyle.GOLD)
	panel.add_child(_nuts)
	_timer = UIStyle.label("", Vector2(300, 26), 9, UIStyle.CREAM)
	panel.add_child(_timer)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(12, 42)
	scroll.size = Vector2(396, 200)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	_list = VBoxContainer.new()
	_list.custom_minimum_size.x = 384
	_list.add_theme_constant_override("separation", 2)
	scroll.add_child(_list)
	_desc = UIStyle.label("", Vector2(12, 248), 10, UIStyle.CREAM, 396)
	panel.add_child(_desc)
	panel.add_child(UIStyle.label("ЛКМ / Enter: купить     E / Esc: закрыть", Vector2(12, 292), 9, UIStyle.GREY))
	visible = false
	GameState.nuts_changed.connect(func(_v: int) -> void: if visible: _refresh())


func is_open() -> bool:
	return visible


func open() -> void:
	if visible:
		return
	visible = true
	_set_player_lock(true)
	Sfx.play("sfx_shop_open")
	_refresh()
	var first := _first_enabled()
	if first:
		first.grab_focus()
	var wm := get_tree().get_first_node_in_group("wave_manager") as WaveManager
	if wm and not wm.state_changed.is_connected(_on_state_changed):
		wm.state_changed.connect(_on_state_changed)


func close() -> void:
	if not visible:
		return
	visible = false
	_set_player_lock(false)
	Sfx.play("sfx_shop_close")


func _process(_delta: float) -> void:
	if not visible:
		return
	var wm := get_tree().get_first_node_in_group("wave_manager") as WaveManager
	if wm:
		_timer.text = tr("До боя: %d с") % ceili(wm.break_time_left)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	var focused := _root.get_viewport().gui_get_focus_owner()
	var focused_id: String = focused.get_meta("id", "") if focused else ""
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_entries = GameState.shop_entries()
	_nuts.text = tr("Орешков: %d") % GameState.nuts
	var refocus: Button = null
	for e in _entries:
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(384, 22)
		b.text = "%s   ·   %d" % [e.name, e.price] + ("" if e.ok else "   (%s)" % e.why)
		if ResourceLoader.exists(e.icon):
			b.icon = load(e.icon)
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 16)
		b.disabled = not e.ok
		b.focus_mode = Control.FOCUS_ALL
		b.set_meta("id", e.id)
		b.pressed.connect(_buy.bind(e.id))
		b.focus_entered.connect(_show_desc.bind(e))
		b.mouse_entered.connect(_show_desc.bind(e))
		_list.add_child(b)
		if e.id == focused_id:
			refocus = b
	if refocus:
		refocus.grab_focus.call_deferred()
	_desc.text = tr("Подойди к часам в перерыве: здесь стволы, улучшения и расходники.")


func _show_desc(e: Dictionary) -> void:
	_desc.text = "%s. %s" % [e.name, e.desc]


func _buy(id: String) -> void:
	var why := GameState.buy(id)
	if why == "":
		Sfx.play("sfx_shop_buy")
		GameState.say("Куплено!")
	else:
		Sfx.play("sfx_ui_deny")
		GameState.say(why)
	_refresh()


func _first_enabled() -> Button:
	for c in _list.get_children():
		if c is Button and not (c as Button).disabled:
			return c
	return _list.get_child(0) if _list.get_child_count() > 0 else null


func _on_state_changed(state: int) -> void:
	if state != WaveManager.State.BREAK:
		close()


func _set_player_lock(value: bool) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		player.input_locked = value
