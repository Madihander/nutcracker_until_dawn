class_name StripFrames
## SpriteFrames из горизонтальных PNG-лент: одна анимация - один файл.


## anims: {"run": [кадров, fps, зациклить], ...}
static func build(prefix: String, anims: Dictionary) -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	for anim_name: String in anims:
		var spec: Array = anims[anim_name]
		var count: int = spec[0]
		var path := prefix + anim_name + ".png"
		if not ResourceLoader.exists(path):
			push_warning("StripFrames: нет файла %s" % path)
			continue
		var tex: Texture2D = load(path)
		var w := tex.get_width() / count
		var h := tex.get_height()
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, float(spec[1]))
		frames.set_animation_loop(anim_name, bool(spec[2]))
		for i in count:
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(i * w, 0, w, h)
			frames.add_frame(anim_name, atlas)
	return frames


## Один кадр из ленты - для иконок HUD и т.п.
static func frame(path: String, count: int, index: int) -> AtlasTexture:
	var tex: Texture2D = load(path)
	var w := tex.get_width() / count
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(clampi(index, 0, count - 1) * w, 0, w, tex.get_height())
	return atlas
