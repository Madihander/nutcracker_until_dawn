class_name UIStyle
## Общая тема интерфейса из картинок assets/ui/.

const GOLD := Color("ffd23f")
const INK := Color("0b0e1a")
const CREAM := Color("f4ecd8")
const RED := Color("d7192e")
const GREY := Color("8a8fa8")

static var _theme: Theme


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 10
	t.set_color("font_color", "Label", CREAM)
	t.set_color("font_outline_color", "Label", INK)
	t.set_constant("outline_size", "Label", 3)
	var btn_tex: Texture2D = load("res://assets/ui/button.png")
	var names := ["normal", "hover", "pressed"]
	var w := btn_tex.get_width() / 3
	for i in 3:
		var sb := StyleBoxTexture.new()
		var atlas := AtlasTexture.new()
		atlas.atlas = btn_tex
		atlas.region = Rect2(i * w, 0, w, btn_tex.get_height())
		sb.texture = atlas
		sb.set_texture_margin_all(3)
		sb.set_content_margin_all(4)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		t.set_stylebox(names[i], "Button", sb)
	var focus := t.get_stylebox("hover", "Button").duplicate() as StyleBoxTexture
	focus.modulate_color = Color(1.2, 1.1, 0.8)
	t.set_stylebox("focus", "Button", focus)
	var disabled := t.get_stylebox("normal", "Button").duplicate() as StyleBoxTexture
	disabled.modulate_color = Color(0.6, 0.6, 0.6)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_color("font_color", "Button", CREAM)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_focus_color", "Button", GOLD)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", GREY)
	t.set_color("font_outline_color", "Button", INK)
	t.set_constant("outline_size", "Button", 3)
	t.set_font_size("font_size", "Button", 10)
	t.set_color("default_color", "RichTextLabel", CREAM)
	t.set_color("font_outline_color", "RichTextLabel", INK)
	t.set_constant("outline_size", "RichTextLabel", 3)
	_theme = t
	return t


## Рамка из картинки (дерево, золото и т.п.), растягивается по краям.
## Рамки окон - 9-slice: картинка маленькая, углы с
## орнаментом рисуются как есть, края и середина растягиваются до нужного размера.
## Ширина угла в пикселях = margin; художник рисует углы именно такого размера.
const DIALOGUE_MARGIN := 16   ## assets/ui/dialogue_box.png, 96×48, углы 16×16
const SHOP_MARGIN := 16       ## assets/ui/shop_panel.png, 96×96, углы 16×16
const NAMEPLATE_MARGIN := 4   ## assets/ui/nameplate.png, 80×16


static func panel(path: String, rect: Rect2, margin: int = 6) -> NinePatchRect:
	var p := NinePatchRect.new()
	p.texture = load(path)
	p.patch_margin_left = margin
	p.patch_margin_top = margin
	p.patch_margin_right = margin
	p.patch_margin_bottom = margin
	p.position = rect.position
	p.size = rect.size
	return p


static func label(text: String, pos: Vector2, size: int = 10, color: Color = CREAM, width: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if width > 0.0:
		l.size.x = width
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(120, 18)
	b.pressed.connect(on_press)
	b.pressed.connect(func() -> void: Sfx.play("sfx_ui_click"))
	b.mouse_entered.connect(func() -> void:
		Sfx.play("sfx_ui_hover", 0.05, -8.0)
		b.grab_focus())
	return b


## Затемнение всего экрана.
static func dim(alpha: float = 0.5) -> ColorRect:
	var c := ColorRect.new()
	c.color = Color(0, 0, 0, alpha)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	return c
