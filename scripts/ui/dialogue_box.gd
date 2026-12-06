class_name DialogueBox
extends CanvasLayer
## Окно диалога: портрет и текст по буквам, игра на паузе. Держать Esc 1 с - пропустить сцену.
## Реплики - resources/dialogue/*.gd.

signal finished
signal event(name: String)

const SPEAKERS := {
	"nutcracker": {"name": "Щелкунчик", "color": Color("d7192e"), "voice": "sfx_voice_nutcracker",
		"portrait": "res://assets/portraits/portrait_nutcracker.png"},
	"king": {"name": "Мышиный король", "color": Color("6b3fa0"), "voice": "sfx_voice_king",
		"portrait": "res://assets/portraits/portrait_king.png"},
	"drosselmeyer": {"name": "Дроссельмейер", "color": Color("2f5fb8"), "voice": "sfx_voice_drosselmeyer",
		"portrait": "res://assets/portraits/portrait_drosselmeyer.png"},
}
const CHARS_PER_SEC := 40.0
const PAUSES := {",": 0.1, ".": 0.25, "!": 0.25, "?": 0.25, "…": 0.4}
const SKIP_HOLD := 1.0
const BOX_Y := 244.0

var _lines: Array = []
var _i := -1
var _progress := 0.0
var _wait := 0.0
var _active := false
var _skip_hold := 0.0
var _paused_by_me := false
var _shake := false
var _total := 0
var _plain := ""

var _root: Control
var _dim: ColorRect
var _box: Control
var _portrait_frame: NinePatchRect
var _portrait: TextureRect
var _plate: NinePatchRect
var _name: Label
var _text: RichTextLabel
var _arrow: Control
var _skip_btn: Button
var _skip_bar: ColorRect


func _ready() -> void:
	add_to_group("dialogue_box")
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false


func is_active() -> bool:
	return _active


func play(lines: Array) -> void:
	_lines = lines
	_i = -1
	_active = true
	visible = true
	_paused_by_me = not get_tree().paused
	get_tree().paused = true
	if GameState.skip_dialogue:
		for line: Dictionary in lines:
			if line.has("event"):
				event.emit(line.event)
		_finish.call_deferred()
		return
	_box.position.y = 360.0
	create_tween().tween_property(_box, "position:y", BOX_Y, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_next()


func _next() -> void:
	_i += 1
	if _i >= _lines.size():
		_finish()
		return
	var line: Dictionary = _lines[_i]
	var who: String = line.get("speaker", "")
	var narrator := not SPEAKERS.has(who)
	_portrait_frame.visible = not narrator
	_plate.visible = not narrator
	_text.position.x = 24.0 if narrator else 116.0
	_text.size.x = 560.0 if narrator else 476.0
	if narrator:
		_text.text = "[i][color=#b8c8e8]%s[/color][/i]" % tr(line.get("text", ""))
	else:
		var sp: Dictionary = SPEAKERS[who]
		_name.text = tr(sp.name)
		_plate.self_modulate = sp.color
		_plate.size.x = maxf(80.0, _name.get_minimum_size().x + 16.0)
		_portrait.texture = _portrait_frame_tex(sp.portrait, int(line.get("emotion", 0)))
		_text.text = tr(line.get("text", ""))
	_text.visible_characters = 0
	_plain = _text.get_parsed_text()
	_total = _plain.length()
	_progress = 0.0
	_wait = 0.0
	_shake = line.get("shake", false)
	if line.has("sfx"):
		Sfx.play(line.sfx)
	if line.has("event"):
		event.emit(line.event)


func _process(delta: float) -> void:
	if not _active:
		return
	if Input.is_action_pressed("pause"):
		_skip_hold += delta
		if _skip_hold >= SKIP_HOLD:
			Sfx.play("sfx_dialog_skip")
			_skip_all()
			return
	else:
		_skip_hold = 0.0
	_skip_bar.size.x = 112.0 * clampf(_skip_hold / SKIP_HOLD, 0.0, 1.0)

	if _text.visible_characters < _total:
		if _wait > 0.0:
			_wait -= delta
		else:
			_progress += delta * CHARS_PER_SEC
			while int(_progress) > _text.visible_characters and _text.visible_characters < _total:
				_text.visible_characters += 1
				var ch := _plain[_text.visible_characters - 1]
				if ch != " " and _text.visible_characters % 2 == 0:
					var who: String = _lines[_i].get("speaker", "")
					if SPEAKERS.has(who):
						Sfx.play(SPEAKERS[who].voice, 0.05, -6.0)
				if PAUSES.has(ch):
					_wait = PAUSES[ch]
					_progress = _text.visible_characters
					break
	var done := _text.visible_characters >= _total
	var tick := int(Time.get_ticks_msec() / 350) % 2
	if _arrow is TextureRect:
		_arrow.visible = done  # картинка: прыгает между двумя кадрами
		(_arrow as TextureRect).texture = StripFrames.frame("res://assets/ui/next_arrow.png", 2, tick)
	else:
		_arrow.visible = done and tick == 0
	var base := Vector2(_text.position.x, 14.0)
	_text.position = base + (Vector2(randf_range(-1, 1), randf_range(-1, 1)) if _shake and not done else Vector2.ZERO)


func _input(e: InputEvent) -> void:
	if not _active:
		return
	if e.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton and _skip_btn.get_global_rect().has_point((e as InputEventMouseButton).position):
		return  # клик по «Пропустить» - пусть получит кнопка
	if e.is_action_pressed("attack") or e.is_action_pressed("interact") or e.is_action_pressed("skip_break") \
			or (e is InputEventKey and (e as InputEventKey).pressed and not e.is_echo() and (e as InputEventKey).physical_keycode == KEY_SPACE):
		get_viewport().set_input_as_handled()
		_advance()


func _advance() -> void:
	if _text.visible_characters < _total:
		_text.visible_characters = _total
		return
	Sfx.play("sfx_dialog_next", 0.05, -4.0)
	_next()


## Пропуск сцены: события оставшихся реплик всё равно срабатывают (окно должно разбиться).
func _skip_all() -> void:
	for j in range(_i + 1, _lines.size()):
		var line: Dictionary = _lines[j]
		if line.has("event"):
			event.emit(line.event)
	_finish()


func _finish() -> void:
	if not _active:
		return
	_active = false
	_skip_hold = 0.0
	var tween := create_tween()
	tween.tween_property(_box, "position:y", 360.0, 0.2)
	await tween.finished
	visible = false
	if _paused_by_me:
		get_tree().paused = false
	finished.emit()


func _portrait_frame_tex(path: String, emotion: int) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	var h := tex.get_height()
	var count := maxi(1, tex.get_width() / h)
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(clampi(emotion, 0, count - 1) * h, 0, h, h)
	return atlas


## Стрелка «дальше»: assets/ui/next_arrow.png - 2 кадра 8×8 (вверх и на пиксель ниже).
## Нет картинки - значок ▼ текстом.
func _make_arrow() -> Control:
	var path := "res://assets/ui/next_arrow.png"
	if not ResourceLoader.exists(path):
		return UIStyle.label("▼", Vector2(588, 86), 10, UIStyle.GOLD)
	var rect := TextureRect.new()
	rect.position = Vector2(590, 88)
	rect.size = Vector2(8, 8)
	rect.texture = StripFrames.frame(path, 2, 0)
	return rect


func _build() -> void:
	_root = Control.new()
	_root.theme = UIStyle.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_dim = UIStyle.dim(0.5)
	_root.add_child(_dim)

	_box = Control.new()
	_box.position = Vector2(16, BOX_Y)
	_box.size = Vector2(608, 104)
	_root.add_child(_box)
	_box.add_child(UIStyle.panel("res://assets/ui/dialogue_box.png", Rect2(0, 0, 608, 104), UIStyle.DIALOGUE_MARGIN))

	# рамка портрета - своя картинка 100×100 (если её нет - та же рамка окна)
	var frame_path := "res://assets/ui/portrait_frame.png"
	if ResourceLoader.exists(frame_path):
		_portrait_frame = UIStyle.panel(frame_path, Rect2(2, 2, 100, 100), 4)
	else:
		_portrait_frame = UIStyle.panel("res://assets/ui/dialogue_box.png", Rect2(2, 2, 100, 100), 4)
	_box.add_child(_portrait_frame)
	_portrait = TextureRect.new()
	_portrait.position = Vector2(2, 2)
	_portrait.size = Vector2(96, 96)
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_portrait_frame.add_child(_portrait)

	_plate = UIStyle.panel("res://assets/ui/nameplate.png", Rect2(112, -14, 100, 16), UIStyle.NAMEPLATE_MARGIN)
	_box.add_child(_plate)
	_name = UIStyle.label("", Vector2(8, 1), 10, UIStyle.CREAM)
	_plate.add_child(_name)

	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.position = Vector2(116, 14)
	_text.size = Vector2(476, 80)
	_text.scroll_active = false
	_text.add_theme_font_size_override("normal_font_size", 12)
	_text.add_theme_font_size_override("italics_font_size", 12)
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_box.add_child(_text)

	_arrow = _make_arrow()
	_box.add_child(_arrow)

	_skip_btn = UIStyle.button("Пропустить", _skip_all)
	_skip_btn.position = Vector2(512, 8)
	_skip_btn.custom_minimum_size = Vector2(112, 16)
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_root.add_child(_skip_btn)
	_root.add_child(UIStyle.label("или держи Esc", Vector2(528, 26), 8, UIStyle.GREY))
	_skip_bar = ColorRect.new()
	_skip_bar.color = UIStyle.GOLD
	_skip_bar.position = Vector2(512, 38)
	_skip_bar.size = Vector2(0, 2)
	_root.add_child(_skip_bar)
